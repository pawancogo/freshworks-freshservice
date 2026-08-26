# `let` to `let!` for Eager Setup
**Contributor**: anupama (bc32176, tva_backup, 50+ files)

**Symptom**: Test fails because a record doesn't exist when expected. Passes when run alone (because another `let!` or `before` triggers the lazy `let`).

**Before:**
```ruby
let(:requester) { FactoryBot.create(:user, account: @account) }
let(:workspace1) { Account.current.workspaces.create(name: 'it', display_id: 1) }
let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, account: @account) }
```

**After:**
```ruby
let!(:requester) { FactoryBot.create(:user, account: @account) }
let!(:workspace1) { Account.current.workspaces.create(name: 'it', display_id: 1) }
let!(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, account: @account) }
```

**Why**: `let` is lazy-evaluated (only when referenced). If the record is needed as a side effect (e.g., a `before` hook queries all users, or a callback depends on the workspace existing), `let` won't create it in time. `let!` forces creation before the example runs.

**When to use `let!`:**
- Record is referenced in `before` hooks or other `let!` blocks
- Record must exist as a DB side effect (queried by application code, not just test code)
- Record is part of a collection that the test asserts on

---
