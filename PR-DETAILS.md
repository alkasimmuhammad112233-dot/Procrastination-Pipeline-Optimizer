## Overview

This pull request introduces two smart contracts that gamify procrastination into a measurable, blockchain-based productivity system. The implementation provides task priority amplification and deadline optimization algorithms.

## Changes

### New Smart Contracts

#### 1. `low-stakes-task-amplifier.clar` (280 lines)

A contract that transforms minor tasks into high-priority items through mathematical amplification:

**Core Features:**
- Task registration with customizable base priority (1-10 scale)
- Priority amplification with multiplier system (up to 10x boost)
- Completion tracking with automated scoring
- User statistics aggregation
- Historical amplification tracking

**Public Functions:**
- `register-task` - Creates new task with title, description, and base priority
- `amplify-task-priority` - Applies multiplier to boost task urgency
- `complete-task` - Marks task complete and calculates performance score
- `update-task-description` - Modifies task details

**Read-Only Functions:**
- `get-task` - Retrieves task details
- `get-user-stats` - Returns user performance metrics
- `get-amplified-priority` - Previews priority after amplification
- `get-completion-rate` - Calculates user's task completion percentage

**Data Structures:**
- Task records with owner, metadata, priority metrics, and completion status
- User statistics tracking total tasks, completions, and scores
- Amplification history for audit trail

#### 2. `deadline-chicken-simulator.clar` (398 lines)

A contract that calculates the optimal "last safe minute" to start tasks using complexity-based algorithms:

**Core Features:**
- Deadline registration with complexity scoring (1-10)
- Automatic "safe start time" calculation
- Risk assessment (low/medium/high levels)
- Performance tracking with on-time completion scoring
- Historical accuracy analysis for future predictions

**Public Functions:**
- `register-deadline` - Creates deadline with task name, deadline block, complexity, and buffer
- `start-deadline` - Records actual task start time
- `complete-deadline` - Marks completion and calculates performance metrics
- `assess-current-risk` - Evaluates current risk level based on remaining time

**Read-Only Functions:**
- `get-deadline` - Retrieves deadline information
- `get-user-performance` - Returns user's deadline management stats
- `calculate-optimal-start` - Computes recommended start block
- `get-success-rate` - Calculates percentage of deadlines met

**Data Structures:**
- Deadline records with complexity, buffer, and timing data
- User performance metrics (met/missed deadlines, scores)
- Complexity history for accuracy tracking
- Risk assessments at various timestamps

### Algorithm Highlights

**Priority Amplification:**
```clarity
amplified = base-priority * multiplier (capped at 100)
completion-score = f(priority-factor, time-factor)
```

**Deadline Calculation:**
```clarity
required-blocks = complexity * 10 * (1 + buffer/100)
safe-start = deadline-block - required-blocks
risk-level = f(blocks-remaining / required-blocks)
```

**Performance Scoring:**
- Base score for on-time completion (500 points)
- Complexity bonus (50 points per complexity level)
- Risk-taking bonus (100 points per risk level)
- Early completion bonus (half of blocks early)
- Maximum score: 1000 points

### Technical Implementation

**Contract Standards:**
- Zero cross-contract calls (fully independent)
- No trait usage
- Principal-based access control
- Comprehensive error handling with specific error codes
- Read-only functions for gas-efficient queries

**Data Management:**
- Efficient map structures keyed by IDs
- Counter-based unique identifiers
- Optional types for nullable fields
- Tuple returns for multi-value results

**Security Features:**
- Owner-only modifications
- Input validation (range checks)
- State checks (completion status)
- Deadline validation (future blocks only)

## Testing

Contracts pass `clarinet check` with zero errors and 16 minor warnings (unchecked data warnings are expected for user inputs).

**Validation:**
- Syntax correctness verified
- Type safety confirmed
- Function signatures validated
- Data structure integrity checked

## Configuration Updates

- **Clarinet.toml**: Added both contracts with proper configuration
- **Package.json**: Maintained existing test framework setup
- **Test files**: Generated scaffolding for unit tests

## Use Cases

1. **Personal Productivity**: Track and gamify task completion with priority boosting
2. **Deadline Management**: Calculate optimal start times for complex projects
3. **Behavioral Analytics**: Analyze on-chain procrastination patterns
4. **Performance Benchmarking**: Compare completion rates across users

## Future Enhancements

- Cross-contract integration for linked tasks
- NFT rewards for achievement milestones
- Machine learning models for improved predictions
- Calendar system integration
- Mobile notification support

## Code Quality

- **Line Count**: 
  - `low-stakes-task-amplifier.clar`: 280 lines
  - `deadline-chicken-simulator.clar`: 398 lines
  - Total: 678 lines of production Clarity code

- **Documentation**: Comprehensive inline comments explaining logic
- **Naming**: Clear, descriptive function and variable names
- **Structure**: Logical organization (constants → variables → maps → functions)

## Breaking Changes

None - this is a new feature addition with no existing dependencies.

## Deployment Notes

Contracts are independent and can be deployed in any order. No initialization steps required beyond deployment.

---

**Ready for review and merge to main.**
