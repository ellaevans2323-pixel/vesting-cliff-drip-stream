# Multi-Token Stream Design

## Current State

Each `VestingSchedule` holds a single `token: Address`. One stream per recipient, one token per stream.

```rust
pub struct VestingSchedule {
    pub sponsor: Address,
    pub token: Address,      // single token
    pub rate: i128,
    pub start_ledger: u32,
    pub cliff_ledger: u32,
    pub end_ledger: u32,
    pub claimed: i128,
}
```

---

## Option A — Multiple Independent Streams per Recipient

Allow a recipient to hold N streams, each with its own token, rate, and cliff.

**Storage key change**

```rust
// current
DataKey::Schedule(recipient: Address)

// proposed
DataKey::Schedule(recipient: Address, stream_id: u32)
DataKey::StreamCount(recipient: Address)
```

**API change**

```rust
// create returns a stream_id
pub fn create_vesting_stream(..., token: Address, ...) -> Result<u32, VestingError>

// claim targets one stream
pub fn claim_vested(env: Env, recipient: Address, stream_id: u32) -> Result<i128, VestingError>

// cancel targets one stream
pub fn cancel_stream(env: Env, sponsor: Address, recipient: Address, stream_id: u32) -> Result<(), VestingError>
```

**Tradeoffs**

| | Pro | Con |
|---|---|---|
| Flexibility | Any token, any rate, per stream | More storage entries per recipient |
| Isolation | Each stream cliffs/ends independently | Callers must iterate stream IDs to claim all |
| Complexity | Minimal struct change | stream_id management; front-end UX |

---

## Option B — Token List Inside a Single Stream

Embed a `Vec<(Address, i128)>` (token, rate) pairs inside one `VestingSchedule`. All tokens share the same cliff and duration.

```rust
pub struct VestingSchedule {
    pub sponsor: Address,
    pub tokens: Vec<(Address, i128)>,  // (token, rate) pairs
    pub start_ledger: u32,
    pub cliff_ledger: u32,
    pub end_ledger: u32,
    pub claimed: Vec<i128>,            // claimed[i] mirrors tokens[i]
}
```

**Tradeoffs**

| | Pro | Con |
|---|---|---|
| Atomic cliff | One cliff for all tokens | All tokens must share schedule |
| Single storage entry | No stream_id bookkeeping | Vec serialization cost grows with token count |
| Simple claim | One call claims all tokens | Partial-token cancellation is complex |

---

## Option C — Token Map via Separate Storage Keys (Recommended)

Keep the existing `VestingSchedule` (minus the `token` field) as the schedule anchor, and store per-token state under a separate key.

```rust
// anchor — no token field
DataKey::Schedule(recipient: Address)

// per-token balance
DataKey::TokenStream(recipient: Address, token: Address)

pub struct TokenStream {
    pub rate: i128,
    pub claimed: i128,
}
```

**API change** — additive, not breaking for single-token use:

```rust
pub fn add_token_to_stream(
    env: Env,
    sponsor: Address,
    recipient: Address,
    token: Address,
    rate: i128,
) -> Result<(), VestingError>

pub fn claim_token(env: Env, recipient: Address, token: Address) -> Result<i128, VestingError>
```

**Tradeoffs**

| | Pro | Con |
|---|---|---|
| Additive | Existing single-token API unchanged | Sponsor must call `add_token_to_stream` per token |
| Fine-grained | Cancel/claim one token independently | More storage keys |
| TTL | Each `TokenStream` bumped independently | Caller must enumerate tokens (no on-chain list) |

---

## Storage Impact Comparison

| Option | Entries per stream | Extra per token |
|---|---|---|
| A (multiple streams) | 1 Schedule + 1 StreamCount | 1 Schedule entry |
| B (Vec inside struct) | 1 Schedule | O(n) inline in Schedule |
| C (separate keys) | 1 Schedule + 1 StreamCount | 1 TokenStream entry |

Soroban charges per-entry rent. Options A and C are similar in cost. Option B avoids extra keys but pays serialization cost inside a single entry.

---

## Recommendation

**Option C** for existing deployments (non-breaking) or **Option A** for a clean v2 redesign. Option B is the simplest structurally but the inflexibility of a shared schedule makes it unsuitable for tokens with different vesting curves.

---

## Open Questions

1. Should the sponsor be allowed to add tokens after stream creation, or only at creation time?
2. How should `cancel_stream` behave when only some tokens have passed the cliff?
3. Should there be an on-chain enumeration of tokens per recipient, or is off-chain indexing sufficient?
