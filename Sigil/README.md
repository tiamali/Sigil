# Sigil Smart Contract

A Clarity smart contract implementing a multi-signature system for a magical guild that requires elder consensus for executing rituals (transactions). This contract provides a thematic wrapper around multi-sig functionality with role-based access control.

## Overview

The Sigil operates as a decentralized autonomous guild where:
- An **Archmage** (contract deployer) manages the elder circle
- **Elders** can propose and bless rituals
- **Rituals** require a minimum number of blessings (harmony threshold) to execute
- **Wisdom** is tracked for each elder based on their participation

## Key Features

- **Multi-signature functionality** with configurable threshold
- **Role-based access control** (Archmage and Elders)
- **Time-limited rituals** that fade after a specified duration
- **Wisdom tracking** for elder participation
- **Flexible ritual types** including STX transfers
- **Emergency controls** for the Archmage

## Contract Structure

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `archmage` | `tx-sender` | Contract deployer with administrative privileges |
| Error codes | `u100-u109` | Various error conditions |

### Data Variables

- `harmony-threshold`: Minimum blessings required to complete a ritual (default: 3)
- `ritual-counter`: Auto-incrementing ritual ID counter
- `ritual-duration-moons`: Time limit for rituals in blocks (default: 1440 blocks ≈ 24 hours)

### Data Maps

- `elder-circle`: Tracks which principals are elders
- `elder-wisdom`: Tracks participation score for each elder
- `rituals`: Stores ritual details and status
- `elder-blessings`: Tracks which elders blessed which rituals

## Functions

### Read-Only Functions

#### `(get-harmony-threshold)`
Returns the current blessing threshold required for ritual completion.

#### `(is-elder (mage principal))`
Checks if a principal is an elder in the circle.

#### `(get-elder-wisdom (elder principal))`
Returns the wisdom score for an elder.

#### `(get-ritual (ritual-id uint))`
Retrieves ritual details by ID.

#### `(has-blessed (ritual-id uint) (elder principal))`
Checks if an elder has already blessed a specific ritual.

#### `(get-active-rituals)`
Returns the current ritual counter (total rituals created).

#### `(is-ritual-faded (ritual-id uint))`
Checks if a ritual has exceeded its time limit.

### Administrative Functions (Archmage Only)

#### `(initiate-elder (new-elder principal))`
Adds a new elder to the circle.
- **Access**: Archmage only
- **Validation**: Elder must not already exist

#### `(banish-elder (elder-to-banish principal))`
Removes an elder from the circle and deletes their wisdom.
- **Access**: Archmage only
- **Validation**: Elder must exist

#### `(set-harmony-threshold (new-threshold uint))`
Updates the minimum blessings required for ritual completion.
- **Access**: Archmage only
- **Validation**: Threshold must be greater than 0

#### `(emergency-seal)`
Emergency function for administrative control.
- **Access**: Archmage only

### Elder Functions

#### `(invoke-ritual (incantation string) (blessed-one optional<principal>) (mana-cost optional<uint>))`
Creates a new ritual proposal.
- **Access**: Elders only
- **Returns**: Ritual ID
- **Effects**: 
  - Increments elder's wisdom
  - Auto-blesses the ritual (invoker's blessing)
  - Sets ritual status to active

#### `(bless-ritual (ritual-id uint))`
Adds an elder's blessing to an active ritual.
- **Access**: Elders only
- **Validation**: 
  - Ritual exists and is not completed
  - Ritual has not faded
  - Elder has not already blessed this ritual
- **Effects**: Increments elder's wisdom

#### `(complete-ritual (ritual-id uint))`
Marks a ritual as completed once harmony threshold is reached.
- **Access**: Elders only
- **Validation**: 
  - Sufficient blessings received
  - Ritual not completed or faded

#### `(channel-mana-transfer (ritual-id uint))`
Executes an STX transfer ritual with multi-sig approval.
- **Access**: Elders only
- **Validation**: 
  - Ritual has "transfer" incantation
  - Sufficient blessings received
  - Valid recipient and amount specified
- **Effects**: Transfers STX and marks ritual complete

## Usage Examples

### Setting Up the Guild

```clarity
;; Deploy contract (caller becomes Archmage)

;; Add elders to the circle
(contract-call? .mystic-order initiate-elder 'SP1ABC...)
(contract-call? .mystic-order initiate-elder 'SP2DEF...)
(contract-call? .mystic-order initiate-elder 'SP3GHI...)

;; Set harmony threshold (e.g., require 2 out of 3 elders)
(contract-call? .mystic-order set-harmony-threshold u2)
```

### Creating and Executing a Ritual

```clarity
;; Elder proposes a transfer ritual
(contract-call? .mystic-order invoke-ritual 
    "transfer" 
    (some 'SP1RECIPIENT...) 
    (some u1000000)) ;; 1 STX in micro-STX

;; Other elders bless the ritual
(contract-call? .mystic-order bless-ritual u1)

;; Execute the transfer once threshold is met
(contract-call? .mystic-order channel-mana-transfer u1)
```

### Creating a General Ritual

```clarity
;; Elder proposes a governance ritual
(contract-call? .mystic-order invoke-ritual 
    "update-protocol" 
    none 
    none)

;; Other elders bless it
(contract-call? .mystic-order bless-ritual u2)

;; Complete the ritual
(contract-call? .mystic-order complete-ritual u2)
```

## Security Considerations

### Access Control
- Only the Archmage can manage the elder circle and thresholds
- Only elders can propose and bless rituals
- Elders cannot bless the same ritual twice

### Time Limits
- Rituals automatically become invalid after `ritual-duration-moons` blocks
- Prevents indefinite pending rituals

### Multi-Signature Safety
- Configurable threshold ensures no single elder can execute transfers
- Ritual invoker automatically provides first blessing

### Emergency Controls
- Archmage retains emergency seal function for crisis situations
- Elder removal capability for compromised accounts

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-archmage-only` | Function restricted to Archmage |
| u101 | `err-not-elder` | Caller is not an elder |
| u102 | `err-invalid-harmony` | Invalid harmony threshold |
| u103 | `err-already-blessed` | Elder already blessed this ritual |
| u104 | `err-invalid-ritual` | Ritual does not exist or invalid |
| u105 | `err-insufficient-blessings` | Not enough blessings to complete |
| u106 | `err-ritual-faded` | Ritual has exceeded time limit |
| u107 | `err-ritual-completed` | Ritual already completed |
| u108 | `err-elder-exists` | Elder already in circle |
| u109 | `err-elder-not-found` | Elder not found in circle |

## Best Practices

1. **Threshold Management**: Set harmony threshold appropriate for your elder count
2. **Regular Monitoring**: Check for faded rituals to clean up proposals
3. **Wisdom Tracking**: Monitor elder participation through wisdom scores
4. **Emergency Preparedness**: Ensure Archmage key security for emergency functions
5. **Ritual Validation**: Always verify ritual parameters before blessing

## Deployment Notes

- Contract deployer automatically becomes the Archmage
- Default harmony threshold is 3 elders
- Default ritual duration is 1440 blocks (~24 hours)
- STX transfers require the contract to hold sufficient balance