# Explicit Foreign Keys in Factories
**Symptom**: `NameError: '@current_workspace_-99999999'` or `undefined method 'entity_api_name' for nil`. Factories or helpers rely on implicit `Workspace.current` which might be nil or invalid.

**Before:**
```ruby
def create_bo_with_all_field_types
  bo_params = {
    'title' => Faker::Name.name,
    'description' => Faker::Name.name,
    'id_field' => true
  }
  business_object = Account.current.business_objects.new(bo_params)
end
```

**After:**
```ruby
def create_bo_with_all_field_types
  bo_params = {
    'title' => Faker::Name.name,
    'description' => Faker::Name.name,
    'id_field' => true,
    'workspace_id' => Account.current.workspaces.first.display_id
  }
  business_object = Account.current.business_objects.new(bo_params)
end
```

**Why**: If `Workspace.current` is nil, models might generate invalid sentinel IDs like `-99999999`, which then cause `NameError` during memoization variable assignment (e.g., `@current_workspace_-99999999`), or simply fail validation. Explicitly passing a valid `workspace_id` ensures proper test data creation.

---
