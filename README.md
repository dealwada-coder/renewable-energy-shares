
A blockchain-based platform enabling community members to purchase tokenized ownership stakes in solar and wind energy installations. Shareholders receive proportional revenue distributions based on their investment and the energy production output.

## Overview

This smart contract system allows residents and community members to collectively invest in renewable energy infrastructure. By tokenizing ownership shares, the platform democratizes access to clean energy investments that were traditionally only available to large institutional investors.

## Core Features

- **Share Tokenization**: Purchase fractional ownership in renewable energy projects
- **Energy Farm Management**: Track multiple solar/wind installations with detailed metrics
- **Revenue Distribution**: Automated proportional payouts to shareholders based on holdings
- **Production Tracking**: Monitor energy output and financial performance
- **Withdrawal System**: Shareholders can claim accumulated earnings
- **Farm Status Control**: Manage operational states (active, maintenance, decommissioned)
- **Investment Limits**: Configurable maximum and minimum investment thresholds
- **Transparent Accounting**: On-chain records of all transactions and distributions

## Key Functions

### For Investors
- Buy shares in energy farms with STX tokens
- Sell shares back to the contract
- Withdraw accumulated revenue earnings
- View share holdings and earnings

### For Administrators
- Create new renewable energy farm projects
- Record energy production data
- Distribute revenue to shareholders
- Update farm operational status
- Manage pricing and investment parameters

## Farm Information Tracked

- Farm name and installation type (solar/wind)
- Total capacity in kilowatts
- Operational status
- Total shares issued
- Share price
- Lifetime energy production
- Total revenue generated
- Revenue per share metrics

## Economic Model

Shareholders earn revenue proportional to their ownership stake. When energy is sold to the grid or consumers, the contract administrator distributes funds which are automatically allocated based on each investor's share percentage.

## Technical Details

- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- Uses STX as the investment currency
- Implements read-only functions for transparency
- Contains administrative controls for farm management

## Security Considerations

- Only contract owner can create farms and distribute revenue
- Share transfers are validated for sufficient balance
- Withdrawals limited to actual earnings
- Farm status changes restricted to authorized users
- All financial operations emit events for tracking

## Getting Started

1. Deploy the contract to Stacks blockchain
2. Create renewable energy farm entries via `create-energy-farm`
3. Set appropriate share prices and limits
4. Enable community members to purchase shares
5. Record production and distribute revenue periodically

## Use Cases

- Community solar gardens
- Cooperative wind farm investments
- Distributed energy resource funding
- Local renewable energy co-ops
- Neighborhood sustainability initiatives
