# `be` to `eql` for Value Comparisons
**Contributor**: anupama (27b88c1, tva_backup)

**Symptom**: `expect(value).to be(42)` fails intermittently. Passes when Ruby reuses the same integer object, fails when it doesn't (especially after DB reload).

**Before:**
```ruby
expect(change.approval_status).to be(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
expect(approvals.first.reload.approval_type).to be(2)
expect(workflow.workspace_id).to be(global_workspace.display_id)
expect(response.status).to be(200)
```

**After:**
```ruby
expect(change.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
expect(approvals.first.reload.approval_type).to eql(2)
expect(workflow.workspace_id).to eql(global_workspace.display_id)
expect(response.status).to eql(200)
```

**Why**: `be` uses `equal?` (object identity, same `object_id`). Ruby caches small integers (-1 to 256), so `be(200)` works but `be(300)` may fail. After DB reload, integer objects are fresh and `be` fails. `eql` uses `eql?` (value equality), which is correct for comparisons.

---
