# Anti-Pattern: Masking Missing Mandatory Associations with Safe Navigation (`&.`)

**Symptom**: `NoMethodError: undefined method 'id' for nil:NilClass` on an object that *should* exist (like `@account`).

**Anti-Pattern:**
```ruby
# BAD: Masking the error
@ticket = create_ticket(account_id: @account&.id)
```

**Why it's bad**: 
If `account` is `nil` (due to setup failure/leak), using `&.` generates a `WHERE account_id IS NULL` query, masking the root cause and causing confusing downstream errors. Let it fail loudly so the root setup issue can be fixed.

**Correct Approach:**
```ruby
# GOOD: Let it fail loudly if missing, or ensure it is created
@ticket = create_ticket(account_id: @account.id)
```
