# `before(:all)` to `before_all`
**Contributors**: velbharathi (a344e13, PR #34210), salai vinoth (2e60391, PR #36249), anupama (04fa861, 7b9051d)

**Symptom**: Data created in setup leaks to other contexts or persists after the describe block finishes.

**Before:**
```ruby
before(:all) do
  @hardware = @account.ci_types.hardware
  @product = create_itil_product(ci_type_id: @hardware.id, status: 1)
  @vendor = create_itil_vendor(@product.id)
end
```

**After:**
```ruby
before_all do
  @hardware = @account.ci_types.hardware
  @product = create_itil_product(ci_type_id: @hardware.id, status: 1)
  @vendor = create_itil_vendor(@product.id)
end
```

**Why**: `before(:all)` runs outside the transaction. Records persist in the DB after the context ends and can pollute other specs. TestProf's `before_all` wraps the block in a transaction that rolls back after the context.

**Scope of change**: velbharathi's PR #34210 migrated 202 files across asset, devops, document_generator, instance_management, and other components. Salai's PR #36249 covered service_catalog, sla, ticket, workflow_v2, and itam shared examples.

---
