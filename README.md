A decentralized platform connecting farmers and traders for instant grain settlement using STX tokens on the Stacks blockchain.

## Overview

This smart contract enables local agricultural communities to trade grain commodities with transparent pricing, instant settlement, and verified quality standards. Farmers list their harvested grain, traders place orders, and payments are handled automatically through STX transfers.

## Core Features

### Grain Listing Management
- Farmers register grain inventory with type, quantity, price per unit, and quality grade
- Support for multiple grain varieties (wheat, corn, rice, barley, oats)
- Quality classification system (premium, standard, basic)
- Real-time availability tracking

### Order Processing
- Traders browse available grain listings
- Instant order placement with STX escrow
- Automatic matching of buyer and seller
- Settlement upon delivery confirmation

### Payment Settlement
- STX-based payments held in contract escrow
- Release to farmer upon successful delivery
- Dispute resolution mechanism
- Transaction fee structure (2% platform fee)

### Quality Assurance
- Farmers set quality grade for transparency
- Buyers can rate completed transactions
- Reputation tracking for sellers
- Historical performance metrics

## Contract Architecture

The contract maintains several key data structures:

- **Grain Listings**: Active inventory from farmers
- **Orders**: Pending and completed purchase orders
- **User Profiles**: Farmer and trader accounts with reputation scores
- **Settlement Records**: Historical transaction data

## Usage

### For Farmers

1. Register as a grain seller
2. Create listing with grain details and pricing
3. Wait for trader orders
4. Confirm delivery to release payment
5. Build reputation through successful trades

### For Traders

1. Register as a buyer
2. Browse available grain listings
3. Place order with STX payment
4. Confirm receipt after delivery
5. Rate the transaction

## Security Considerations

- All STX payments held in contract escrow until delivery confirmation
- Only listing owner can mark orders as delivered
- Only buyer can confirm receipt and release payment
- Contract owner can resolve disputes
- Minimum and maximum quantity limits prevent abuse

## Development

Built with Clarity smart contract language for Stacks blockchain.

### Prerequisites

- Clarinet CLI
- Stacks wallet for testing

### Testing

```bash
clarinet check
clarinet test
```

## Economic Model

- Platform fee: 2% of transaction value
- Minimum order: 10 units
- Maximum single listing: 10,000 units
- Prices denominated in STX per unit (micro-STX)

## Future Enhancements

- Multi-signature delivery confirmation
- Time-locked escrow releases
- Seasonal pricing adjustments
- Bulk discount structures
- Integration with physical delivery services
- Weather-indexed insurance options
