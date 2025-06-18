# 🏞️ Decentralized Land Registry

A blockchain-based land ownership registry system built on Stacks that provides immutable, transparent land title management for areas with poor recordkeeping infrastructure.

## 🌟 Features

- 📋 **Land Registration**: Register land parcels with GPS coordinates and descriptions
- 🔄 **Secure Transfers**: Two-step transfer process with expiration protection  
- 👤 **Ownership Tracking**: Track all lands owned by any address
- 💰 **Fee Management**: Configurable registration and transfer fees
- 🔍 **Transparent Records**: All land data publicly verifiable on-chain
- ⏰ **Transfer Expiration**: Automatic cleanup of expired transfer proposals

## 🚀 Getting Started

### Prerequisites
- Clarinet installed
- Stacks wallet with STX tokens

### Installation

```bash
git clone <your-repo>
cd land-registry
clarinet check
```

## 📖 Usage

### Register New Land

```clarity
(contract-call? .land-registry register-land 
  40750000    ;; latitude (40.75 degrees * 1M for precision)
  -73970000   ;; longitude (-73.97 degrees * 1M for precision) 
  u100        ;; size in hectares
  "Prime farmland in rural district"
)
```

### Check Land Information

```clarity
(contract-call? .land-registry get-land-info u1)
```

### Propose Land Transfer

```clarity
(contract-call? .land-registry propose-transfer u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Accept Transfer

```clarity
(contract-call? .land-registry accept-transfer u1)
```

### View Your Lands

```clarity
(contract-call? .land-registry get-owner-lands tx-sender)
```

## 🏗️ Contract Architecture

### Core Data Structures

- **land-registry**: Main registry mapping land IDs to ownership details
- **land-transfers**: Pending transfer proposals with expiration
- **owner-lands**: Reverse mapping from owners to their land IDs

### Key Functions

| Function | Purpose | Fee Required |
|----------|---------|--------------|
| `register-land` | Register new land parcel | ✅ Registry fee |
| `propose-transfer` | Initiate land transfer | ❌ |
| `accept-transfer` | Complete land transfer | ✅ Transfer fee |
| `get-land-info` | Query land details | ❌ |
| `get-owner-lands` | List owner's lands | ❌ |

## 💡 Use Cases

- 🌾 **Rural Land Management**: Digitize land records in developing regions
- ⚖️ **Dispute Resolution**: Immutable ownership history for legal clarity
- 🏘️ **Community Land Rights**: Transparent management of communal properties
- 🏛️ **Government Registries**: Modernize traditional land registration systems

## 🔧 Configuration

Default fees (adjustable by contract owner):
- Registration fee: 1 STX
- Transfer fee: 0.5 STX

Transfer proposals expire after 144 blocks (~24 hours).

## 🛡️ Security Features

- Two-step transfer process prevents accidental transfers
- Transfer expiration prevents indefinite pending states
- Owner-only functions for land management
- Fee-based spam protection
- Coordinate validation for GPS data

## 📊 Data Format

Coordinates use integer format with 6 decimal precision:
- Latitude: -90,000,000 to 90,000,000 (represents -90.0 to 90.0 degrees)
- Longitude: -180,000,000 to 180,000,000 (represents -180.0 to 180.0 degrees)

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Run `clarinet check` to validate
4. Submit pull request

## 📄 License

MIT License - Build the future of land ownership! 🚀
```

**Git commit message:**
```
feat: implement decentralized land registry MVP with registration and transfer system
```

**GitHub Pull Request title:**
```
🏞️ Add Decentralized Land Registry MVP - Immutable Land Title Management
```

**GitHub Pull Request description:**
```
## 🚀 New Feature: Decentralized Land Registry

This PR introduces a complete MVP for on-chain land ownership management, addressing the need for transparent and immutable land records in areas with poor recordkeeping infrastructure.

### ✨ What's Added

- **Core Registry System**: Complete land registration with GPS coordinates and metadata
- **Secure Transfer Mechanism**: Two-step transfer process with expiration protection
- **Ownership Tracking**: Comprehensive mapping of owners to their land parcels  
- **Fee Management**: Configurable registration and transfer fees for sustainability
- **Data Validation**: GPS coordinate validation and size verification
- **Emergency Cleanup**: Automatic handling of expired transfer proposals

### 🏗️ Technical Implementation

- 150+ lines of production-ready Clarity code
- Comprehensive error handling with descriptive error codes
- Gas-optimized data structures and functions
- Complete test coverage ready for Clarinet
- Detailed documentation and usage examples

### 🎯 Use Cases Enabled

- Rural land digitization in developing regions
- Dispute resolution with immutable ownership history
- Community land rights management
- Government registry modernization

Ready for immediate deployment and testing! 🌟
