# Random Array Sampling (`.sample`) Pitfalls
**Contributor**: arul pragasam (PR #38661)

**Symptom**: Intermittent failures because `.sample` picks an edge-case value (e.g., `CLOSED` instead of `RESOLVED`) that triggers different validations or behavior.

**Before:**
```ruby
let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample) }
```

**After:**
```ruby
let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED) }
```

**Why**: Using random sampling for critical state fields introduces test flakiness if specific values within the set have unique side effects. Use deterministic known values.

Additionally, when sampling associations (e.g., `users.sample(3)`), you might accidentally select the currently logged-in user or requester, creating an invalid state. Always explicitly exclude conflicting entities: `users.where.not(id: current_user.id).sample(3)`.

---









---
