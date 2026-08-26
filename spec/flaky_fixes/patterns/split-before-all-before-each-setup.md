# Split `before_all`/`before(:each)` Setup
**Contributor**: anupama (c22329a, dba694b, tva_backup)

**Symptom**: Records created in `before_all` are shared across examples but get mutated, causing later examples to see unexpected state.

**Before:**
```ruby
before_all do
  @account = Account.first.make_current
  @ticket = create_ticket(status: :open)
  @approval = create_approval(ticket: @ticket)
end
```

**After:**
```ruby
before_all do
  @account = Account.first.make_current
end

before(:each) do
  @ticket = create_ticket(status: :open)
  @approval = create_approval(ticket: @ticket)
end
```

**Why**: `before_all` data is shared and rolled back only after the entire context. If one example changes `@ticket.status`, the next example sees that change. Moving mutable data to `before(:each)` gives each example a fresh copy via transactional rollback.

**Rule of thumb**: Immutable reference data (account, config) in `before_all`. Mutable test subjects (tickets, approvals) in `before(:each)`.

---
