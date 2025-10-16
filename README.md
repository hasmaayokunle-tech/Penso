
## Overview

Penso is a blockchain-based micro-pension system designed specifically for gig workers and freelancers who don't have access to traditional employer-sponsored retirement plans. The system tokenizes pension contributions, allowing for flexible, transparent, and portable retirement savings.

## Problem Statement

Gig workers face significant challenges in retirement planning:
- No employer-sponsored 401(k) or pension plans
- Irregular income makes consistent savings difficult
- Limited access to professional financial planning
- Lack of transparency in traditional pension funds
- High fees and minimum requirements from traditional providers

## Solution

Penso provides a decentralized, tokenized micro-pension system that:
- Allows small, flexible contributions (as low as $1)
- Issues pension tokens representing ownership in the fund
- Implements automatic vesting schedules
- Provides transparent, on-chain tracking
- Enables partial withdrawals for emergency situations
- Offers competitive returns through smart contract automation

## Key Features

### 🪙 Pension Tokens
- Each contribution mints pension tokens proportional to the amount
- Tokens represent ownership in the pension fund
- Fully transferable and can be used as collateral
- Automatic calculation of token value based on fund performance

### 📈 Vesting System
- Gradual vesting over time (standard: 2 years for full vesting)
- Early withdrawal penalties for unvested funds
- Emergency withdrawal provisions with reduced penalties
- Automatic vesting calculations based on contribution date

### 💰 Flexible Contributions
- Minimum contribution: 1 STX (approximately $1)
- No maximum limits
- One-time or recurring contributions supported
- Gas-efficient batch processing for multiple contributions

### 🔒 Security Features
- Multi-signature emergency controls
- Time-locked withdrawals for large amounts
- Transparent fund management
- Immutable contribution history

## Smart Contracts

### 1. Pension Fund Contract (`pension-fund.clar`)
The core contract managing:
- Contribution processing
- Vesting calculations
- Withdrawal logic
- Fund balance management
- Emergency controls

### 2. Pension Token Contract (`pension-token.clar`)
Token management contract handling:
- Token minting for contributions
- Token burning for withdrawals
- Transfer functionality
- Balance tracking
- Token value calculations

## How It Works

### For Contributors (Gig Workers)

1. **Make Contributions**: Send STX to the pension fund
2. **Receive Tokens**: Get pension tokens representing your ownership
3. **Track Vesting**: Monitor your vesting progress over time
4. **Withdraw Funds**: Access vested funds when needed

### Contribution Process
```
Gig Worker → STX → Pension Fund → Pension Tokens → Worker's Wallet
```

### Withdrawal Process
```
Worker → Withdraw Request → Vesting Check → Token Burn → STX Transfer
```

## Vesting Schedule

- **0-6 months**: 0% vested (emergency withdrawal available with 25% penalty)
- **6-12 months**: 25% vested
- **12-18 months**: 50% vested
- **18-24 months**: 75% vested
- **24+ months**: 100% vested

## Token Economics

- **Token Supply**: Unlimited (minted on contribution)
- **Token Value**: Dynamic based on total fund value / total token supply
- **Distribution**: Proportional to contribution amount
- **Burning**: Tokens burned on withdrawal

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd Penso
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Usage Examples

### Making a Contribution
```clarity
(contract-call? .pension-fund contribute u1000000) ;; Contribute 1 STX
```

### Checking Vested Balance
```clarity
(contract-call? .pension-fund get-vested-balance tx-sender)
```

### Withdrawing Funds
```clarity
(contract-call? .pension-fund withdraw u500000) ;; Withdraw 0.5 STX worth
```

## Security Considerations

- All funds are held in the smart contract
- Emergency pause functionality for critical bugs
- Time delays for large withdrawals
- Multi-signature controls for admin functions

## Roadmap

### Phase 1 (Current)
- ✅ Basic contribution and withdrawal system
- ✅ Token minting and burning
- ✅ Simple vesting calculations

### Phase 2 (Planned)
- 🔄 Integration with DeFi yield farming
- 🔄 Advanced vesting options
- 🔄 Mobile app interface

### Phase 3 (Future)
- 📋 Insurance integration
- 📋 Multi-chain support
- 📋 Institutional partnerships

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For questions or support:
- GitHub Issues
- Discord: [Penso Community]
- Email: support@penso.finance

## Disclaimer

This is experimental software. Users should understand the risks involved in DeFi protocols and never invest more than they can afford to lose. Penso is not a registered investment advisor and does not provide financial advice.