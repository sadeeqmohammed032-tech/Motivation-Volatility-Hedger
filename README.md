# Motivation-Volatility-Hedger

A blockchain-based habit management system that hedges against motivation volatility using portfolio-style habit allocation strategies.

## Overview

The Motivation-Volatility-Hedger is a decentralized smart contract system built on Clarity that applies financial hedging principles to habit formation and maintenance. Just as investors protect their portfolios against market volatility, this system protects users against the natural fluctuations in motivation and willpower.

## Problem Statement

Traditional habit-tracking systems operate on binary success/failure models, which create an "all-or-nothing" mentality. When users experience motivation slumps or life disruptions, they often abandon habits completely, losing all accumulated progress. This mirrors the psychological phenomenon of "what the hell" effect in behavioral psychology.

## Solution Architecture

This system implements three interconnected smart contracts that work together to create a robust habit management ecosystem:

### 1. Risk Parity Planner (`risk-parity-planner.clar`)

Balances habit portfolios across cognitive load categories to prevent overconcentration in high-effort activities.

**Key Features:**
- Categorizes habits by cognitive load (low, medium, high)
- Maintains balanced allocation across categories
- Prevents burnout through load distribution
- Tracks habit difficulty scores

**Use Cases:**
- Creating balanced daily routines
- Preventing decision fatigue
- Optimizing energy allocation

### 2. Drawdown Protection (`drawdown-protection.clar`)

Automatically adjusts habit intensity requirements after detecting motivation slumps, preventing complete habit abandonment.

**Key Features:**
- Monitors performance streaks and trends
- Detects motivation drawdowns automatically
- Dynamically reduces intensity requirements
- Implements gradual recovery protocols

**Use Cases:**
- Recovering from illness or life disruptions
- Maintaining habits during high-stress periods
- Preventing complete habit abandonment

### 3. Streak Smoothing (`streak-smoothing.clar`)

Uses rolling average calculations to prevent all-or-nothing drop-offs, providing a more resilient streak tracking mechanism.

**Key Features:**
- Calculates rolling performance averages
- Implements grace periods for missed days
- Provides trend analysis over time windows
- Maintains psychological momentum

**Use Cases:**
- Long-term habit maintenance
- Travel and schedule disruptions
- Building sustainable habit patterns

## Technical Architecture

### Blockchain Platform
- **Language:** Clarity
- **Network:** Stacks Blockchain
- **Contract Type:** Non-custodial, autonomous

### Data Structures

Each contract maintains its own state with the following core data types:

- **Habits:** Unique identifiers with associated metadata
- **Users:** Principal addresses with performance history
- **Metrics:** Time-series data for tracking and analysis
- **Thresholds:** Dynamic parameters that adjust based on performance

### Design Principles

1. **Simplicity:** No cross-contract calls or complex trait dependencies
2. **Autonomy:** Users maintain full control of their data
3. **Transparency:** All calculations and adjustments are auditable on-chain
4. **Privacy:** Habits are identified by IDs, with optional metadata
5. **Resilience:** System continues functioning even if individual contracts fail

## Getting Started

### Prerequisites

```bash
# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.7.0/clarinet-linux-x64.tar.gz | tar xz
mv clarinet /usr/local/bin/

# Verify installation
clarinet --version
```

### Installation

```bash
# Clone the repository
git clone https://github.com/sadeeqmohammed032-tech/Motivation-Volatility-Hedger.git
cd Motivation-Volatility-Hedger

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Contract Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (when ready)
clarinet deploy --mainnet
```

## Usage Examples

### Risk Parity Planner

```clarity
;; Register a new habit with cognitive load category
(contract-call? .risk-parity-planner register-habit 
  u1 
  "Morning Exercise" 
  u2)  ;; medium cognitive load

;; Check portfolio balance
(contract-call? .risk-parity-planner get-load-distribution tx-sender)
```

### Drawdown Protection

```clarity
;; Record habit completion
(contract-call? .drawdown-protection record-completion u1 u100)

;; Check if intensity adjustment needed
(contract-call? .drawdown-protection check-drawdown-status u1)
```

### Streak Smoothing

```clarity
;; Update rolling average
(contract-call? .streak-smoothing update-rolling-average u1 u1)

;; Get current streak with smoothing
(contract-call? .streak-smoothing get-smoothed-streak u1)
```

## Behavioral Economics Foundation

This system is grounded in several key behavioral science principles:

### Loss Aversion
By implementing drawdown protection, users experience smaller perceived losses during motivation slumps, reducing the psychological impact of setbacks.

### Commitment Devices
Blockchain immutability creates a natural commitment device while smart contracts provide automated enforcement without requiring external willpower.

### Temporal Discounting
Rolling averages and streak smoothing reduce the impact of temporal discounting by maintaining visible progress even during short-term setbacks.

### Mental Accounting
Risk parity planning leverages mental accounting by creating separate "buckets" for different habit categories, preventing one area from dominating others.

## Security Considerations

- All contracts are non-custodial; users maintain full control
- No external dependencies or oracle requirements
- Read-only functions for data transparency
- Access control via principal verification
- No upgrade mechanisms; deploy new versions if needed

## Roadmap

### Phase 1: Core Infrastructure ✓
- Three primary smart contracts
- Basic habit registration and tracking
- Initial deployment on testnet

### Phase 2: Enhanced Analytics
- Historical performance queries
- Comparative analysis functions
- Export capabilities for external analysis

### Phase 3: Social Features
- Accountability partnerships
- Anonymous aggregate statistics
- Community challenge mechanisms

### Phase 4: Advanced Algorithms
- Machine learning integration for prediction
- Personalized threshold optimization
- Adaptive difficulty scaling

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/AmazingFeature`)
3. Run tests (`clarinet test`)
4. Commit your changes (`git commit -m 'Add AmazingFeature'`)
5. Push to the branch (`git push origin feature/AmazingFeature`)
6. Open a Pull Request

## Testing

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/risk-parity-planner_test.ts

# Check contract syntax
clarinet check
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Acknowledgments

- Clarity language and Stacks blockchain team
- Behavioral economics research by Daniel Kahneman and Richard Thaler
- Portfolio theory foundations by Harry Markowitz
- Habit formation research by James Clear and BJ Fogg

## Contact

- **GitHub:** [@sadeeqmohammed032-tech](https://github.com/sadeeqmohammed032-tech)
- **Project Link:** [https://github.com/sadeeqmohammed032-tech/Motivation-Volatility-Hedger](https://github.com/sadeeqmohammed032-tech/Motivation-Volatility-Hedger)

## Resources

- [Clarity Language Documentation](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)
- [Stacks Blockchain](https://www.stacks.co/)
- [Behavioral Economics Overview](https://www.behavioraleconomics.com/)

---

**Disclaimer:** This is an experimental project for educational and personal development purposes. Smart contracts are immutable once deployed; use at your own risk.
