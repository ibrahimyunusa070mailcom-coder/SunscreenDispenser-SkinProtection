# SunscreenDispenser-SkinProtection

## Overview

The **SunscreenDispenser-SkinProtection** system is a public blockchain-based infrastructure for managing sunscreen dispensing stations with integrated UV monitoring, product quality tracking, and community health initiatives. This decentralized network enables transparent coordination of public health resources while incentivizing skin cancer prevention efforts.

## System Description

Public sunscreen station network with UV monitoring, product quality tracking, and skin health education. The system provides a decentralized framework for:

- **Sunscreen Station Management**: Track locations, product inventory levels, and SPF ratings
- **UV Index Monitoring**: Real-time UV exposure alerts and peak-hour coordination
- **Product Quality Assurance**: Monitor expiration dates, temperature exposure, and product freshness
- **Community Incentives**: Token-based rewards for donors, sponsors, and health volunteers

## Smart Contracts

### 1. dispenser-location-registry

Maps and manages sunscreen dispenser stations across the network.

**Features:**
- Register new dispenser locations with geographic coordinates
- Track product inventory levels (quantity and SPF ratings)
- Identify high UV exposure zones requiring priority service
- Update station status and capacity information

### 2. uv-index-alert-system

Monitors UV levels and coordinates public health response.

**Features:**
- Record real-time UV index measurements
- Trigger public health alerts when UV levels exceed safe thresholds
- Coordinate peak-hour restocking schedules
- Track historical UV patterns by location

### 3. product-freshness-monitor

Ensures product quality and safety standards.

**Features:**
- Track expiration dates for all dispensed products
- Monitor temperature exposure events that may degrade products
- Flag products requiring replacement
- Coordinate disposal and restocking of expired inventory

### 4. skin-health-rewards

Incentivizes community participation and support.

**Features:**
- Issue token rewards to sunscreen donors
- Recognize station sponsors and maintainers
- Reward skin cancer awareness volunteers
- Track contribution history and impact metrics

## Architecture

```
┌─────────────────────────────────────────┐
│  Public Sunscreen Dispenser Network    │
└─────────────────────────────────────────┘
              │
    ──────────┼──────────
    │         │         │
    ▼         ▼         ▼
┌────────┐ ┌─────────┐ ┌──────────┐
│Location│ │UV Alert │ │Product   │
│Registry│ │ System  │ │Freshness │
└────────┘ └─────────┘ └──────────┘
              │
              ▼
        ┌──────────┐
        │  Rewards │
        │  System  │
        └──────────┘
```

## Technology Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Contract Standard**: Independent contract deployment (no cross-contract dependencies)

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Git

### Installation

```bash
git clone <repository-url>
cd SunscreenDispenser-SkinProtection
clarinet check
```

### Testing

```bash
npm test
```

### Deployment

Each contract can be deployed independently to the Stacks blockchain using Clarinet deployment plans.

## Contract Data Structures

### Dispenser Station
- Location coordinates (latitude/longitude)
- Product inventory (quantity, SPF level)
- Station ID and status
- Last maintenance timestamp

### UV Alert
- Location identifier
- UV index reading
- Timestamp
- Alert severity level

### Product Record
- Batch identifier
- Expiration date
- Temperature exposure log
- Current status

### Reward Record
- Contributor address
- Contribution type
- Token amount
- Timestamp

## Use Cases

1. **Public Health Officials**: Monitor UV levels and ensure adequate sunscreen availability
2. **Station Sponsors**: Track donations and receive recognition tokens
3. **Community Members**: Locate nearest stations and check product availability
4. **Health Volunteers**: Earn rewards for education and outreach activities

## Security Considerations

- All contracts use principal-based access control
- State mutations require appropriate authorization
- Product freshness checks prevent distribution of expired items
- UV alert thresholds prevent false alarms

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting pull requests.

## License

MIT License

## Contact

For questions or support, please open an issue in the repository.
