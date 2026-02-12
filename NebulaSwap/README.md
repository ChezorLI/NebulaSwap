# NebulaSwap

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. NebulaSwap implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

NebulaSwap enables users to:
- Create trading pools for token pairs
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Redeem liquidity and claim proportional pool shares

## Features

### Trading Pools
- **Permissionless Creation**: Anyone can create a new pool for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Deposit Liquidity**: Supply token pairs to earn LP tokens
- **Redeem Liquidity**: Burn LP tokens to withdraw proportional pool shares
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade token-a for token-b or vice versa
- **Quote System**: Preview swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `pool-nonce`: Tracks total number of pools created

### Data Maps
- `swap-pools`: Stores pool metadata and reserve balances
- `lp-balances`: Tracks liquidity provider LP token balances
- `pool-index`: Maps token pairs to pool IDs

### Key Functions

#### Read-Only
- `get-pool`: Retrieve pool data by ID
- `get-lp-balance`: Check LP token balance for a provider
- `find-pool`: Look up pool ID by token pair
- `get-amount-out`: Calculate swap output with fees applied
- `quote-amount-out`: Preview swap result before execution

#### Public
- `create-pool`: Initialise a new trading pool with seed liquidity
- `deposit-liquidity`: Deposit assets and mint LP tokens
- `redeem-liquidity`: Burn LP tokens and withdraw assets
- `swap-a-for-b`: Execute token-a to token-b swap
- `swap-b-for-a`: Execute token-b to token-a swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Pool lacks sufficient reserves |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-pool-exists | Pool already exists for token pair |
| u307 | err-pool-not-found | Pool does not exist |
| u308 | err-insufficient-balance | Insufficient LP token balance |

## Usage Examples

### Creating a Pool
```clarity
(contract-call? .nebulaswap create-pool
  'SP2..token-a
  'SP2..token-b
  u1000000
  u1000000)
```

### Depositing Liquidity
```clarity
(contract-call? .nebulaswap deposit-liquidity
  u0        ;; pool-id
  u500000   ;; amount-a
  u500000   ;; amount-b
  u1000)    ;; min-lp
```

### Swapping Tokens
```clarity
(contract-call? .nebulaswap swap-a-for-b
  u0        ;; pool-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Redeeming Liquidity
```clarity
(contract-call? .nebulaswap redeem-liquidity
  u0       ;; pool-id
  u5000    ;; lp-burned
  u4900    ;; min-a
  u4900)   ;; min-b
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify pool data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to LPs
- **Pricing Model**: Constant product (x*y=k)

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```