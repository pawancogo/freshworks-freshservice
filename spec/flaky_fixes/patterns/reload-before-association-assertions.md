# `.reload` Before Association Assertions
**Contributor**: anupama (3cd44af, tva_backup)

**Symptom**: Association-based assertions pass in defined order but fail in random order because the association is cached from a prior example.

**Before:**
```ruby
test_group.reload
expect(test_group.agents.map(&:email)).to match_array([])

notification = @account.email_notifications.find_by(id: id)
expect(notification.agents.find_by(id: @agent.id)).to be_nil
```

**After:**
```ruby
test_group.reload
test_group.agents.reload
expect(test_group.agents.map(&:email)).to match_array([])

notification = @account.email_notifications.find_by(id: id)
notification.agents.reload
expect(notification.agents.find_by(id: @agent.id)).to be_nil
```

**Why**: `test_group.reload` refreshes the model's own attributes but NOT its cached associations. `test_group.agents` may still return stale data from a previous example. Calling `.reload` on the association forces a fresh DB query.

---
