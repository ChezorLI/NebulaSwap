;; NebulaSwap - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-pool-exists (err u306))
(define-constant err-pool-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant swap-fee-denominator u1000)
(define-constant swap-fee-rate u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var pool-nonce uint u0)

;; Storage Maps
(define-map swap-pools
  { pool-id: uint }
  {
    token-a: principal,
    token-b: principal,
    reserve-a: uint,
    reserve-b: uint,
    lp-supply: uint
  }
)

(define-map lp-balances
  { pool-id: uint, lp: principal }
  { lp-amount: uint }
)

(define-map pool-index
  { owner: principal, token-a: principal, token-b: principal }
  { pool-id: uint }
)

;; Read-only Functions

(define-read-only (get-pool (pool-id uint))
  (map-get? swap-pools { pool-id: pool-id })
)

(define-read-only (get-lp-balance (pool-id uint) (lp principal))
  (default-to 
    { lp-amount: u0 }
    (map-get? lp-balances { pool-id: pool-id, lp: lp })
  )
)

(define-read-only (find-pool (token-a principal) (token-b principal))
  (map-get? pool-index { owner: contract-owner, token-a: token-a, token-b: token-b })
)

(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- swap-fee-denominator swap-fee-rate)) u0))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator (+ (* reserve-in swap-fee-denominator) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (quote-amount-out (pool-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (token-a (get token-a pool))
      (token-b (get token-b pool))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
    )
    (if (is-eq token-in token-a)
      (get-amount-out amount-in reserve-a reserve-b)
      (if (is-eq token-in token-b)
        (get-amount-out amount-in reserve-b reserve-a)
        err-pool-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (create-pool (token-a principal) (token-b principal) (seed-a uint) (seed-b uint))
  (let
    (
      (pool-id (var-get pool-nonce))
      (initial-lp (sqrti (* seed-a seed-b)))
    )
    (asserts! (> seed-a u0) err-zero-amount)
    (asserts! (> seed-b u0) err-zero-amount)
    (asserts! (is-none (find-pool token-a token-b)) err-pool-exists)
    
    ;; Store pool state
    (map-set swap-pools
      { pool-id: pool-id }
      {
        token-a: token-a,
        token-b: token-b,
        reserve-a: seed-a,
        reserve-b: seed-b,
        lp-supply: initial-lp
      }
    )
    
    ;; Register pool
    (map-set pool-index
      { owner: contract-owner, token-a: token-a, token-b: token-b }
      { pool-id: pool-id }
    )
    
    ;; Credit initial LP tokens
    (map-set lp-balances
      { pool-id: pool-id, lp: tx-sender }
      { lp-amount: initial-lp }
    )
    
    ;; Advance nonce
    (var-set pool-nonce (+ pool-id u1))
    
    (ok pool-id)
  )
)

(define-public (deposit-liquidity (pool-id uint) (amount-a uint) (amount-b uint) (min-lp uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (lp-supply (get lp-supply pool))
      (lp-minted (min-of 
        (/ (* amount-a lp-supply) reserve-a)
        (/ (* amount-b lp-supply) reserve-b)
      ))
      (current-lp (get lp-amount (get-lp-balance pool-id tx-sender)))
    )
    (asserts! (> amount-a u0) err-zero-amount)
    (asserts! (> amount-b u0) err-zero-amount)
    (asserts! (>= lp-minted min-lp) err-slippage-exceeded)
    
    ;; Update reserves
    (map-set swap-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-a: (+ reserve-a amount-a),
        reserve-b: (+ reserve-b amount-b),
        lp-supply: (+ lp-supply lp-minted)
      })
    )
    
    ;; Update LP balance
    (map-set lp-balances
      { pool-id: pool-id, lp: tx-sender }
      { lp-amount: (+ current-lp lp-minted) }
    )
    
    (ok lp-minted)
  )
)

(define-public (redeem-liquidity (pool-id uint) (lp-burned uint) (min-a uint) (min-b uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (lp-supply (get lp-supply pool))
      (current-lp (get lp-amount (get-lp-balance pool-id tx-sender)))
      (out-a (/ (* lp-burned reserve-a) lp-supply))
      (out-b (/ (* lp-burned reserve-b) lp-supply))
    )
    (asserts! (> lp-burned u0) err-zero-amount)
    (asserts! (>= current-lp lp-burned) err-insufficient-balance)
    (asserts! (>= out-a min-a) err-slippage-exceeded)
    (asserts! (>= out-b min-b) err-slippage-exceeded)
    
    ;; Update reserves
    (map-set swap-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-a: (- reserve-a out-a),
        reserve-b: (- reserve-b out-b),
        lp-supply: (- lp-supply lp-burned)
      })
    )
    
    ;; Update LP balance
    (map-set lp-balances
      { pool-id: pool-id, lp: tx-sender }
      { lp-amount: (- current-lp lp-burned) }
    )
    
    (ok { out-a: out-a, out-b: out-b })
  )
)

(define-public (swap-a-for-b (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (amount-out (unwrap! (get-amount-out amount-in reserve-a reserve-b) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)
    
    ;; Update reserves
    (map-set swap-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-a: (+ reserve-a amount-in),
        reserve-b: (- reserve-b amount-out)
      })
    )
    
    (ok amount-out)
  )
)

(define-public (swap-b-for-a (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (amount-out (unwrap! (get-amount-out amount-in reserve-b reserve-a) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)
    
    ;; Update reserves
    (map-set swap-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-a: (- reserve-a amount-out),
        reserve-b: (+ reserve-b amount-in)
      })
    )
    
    (ok amount-out)
  )
)