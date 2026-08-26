# Non-Deterministic Test Data (Faker Pitfalls)
**Contributors**: anupama (5e3aa04, 1ba096c, tva_backup), velbharathi (c81ebf7, PR #37261)

**Symptom**: Test fails with duplicate key error or unexpected data when run in random order.

### Faker digits too small

**Before:**
```ruby
@ci_id = Faker::Number.number(digits: 2)
@asset_one_id = Faker::Number.number(digits: 2)
```

**After:**
```ruby
@ci_id = Faker::Number.number(digits: 7)
@asset_one_id = Faker::Number.number(digits: 7)
```

**Why**: `digits: 2` yields only 90 values (10-99). With hundreds of specs, collisions with fixture IDs (like 13, 14) are likely.

### Tiny random IDs used for mismatch assertions

**Before:**
```ruby
let(:sp_disruption_id) { Faker::Number.number(digits: 1).to_i }

before do
  module_mapping.update!(disruption_id: Faker::Number.number(digits: 1).to_i)
end
```

**After:**
```ruby
let(:sp_disruption_id) { 101 }
let(:different_disruption_id) { sp_disruption_id + 1 }

before do
  module_mapping.update!(disruption_id: different_disruption_id)
end
```

**Why**: When the "expected" value and the "mismatch" value both come from a tiny random range, prior files can shift RNG consumption and accidentally make them equal. Tests that are supposed to verify the negative branch then become order-dependent.

### Faker::Lorem.word repeats

**Before:**
```ruby
rte_base_payload = {
  'label' => Faker::Lorem.word,
}
```

**After:**
```ruby
rte_base_payload = {
  'label' => "RTE-#{SecureRandom.hex(8)}",
}
```

**Why**: `Faker::Lorem.word` draws from a small Latin word list causing uniqueness constraint violations. `SecureRandom.hex(8)` generates 16-char hex strings with negligible collision probability.

### Global Search Collisions
Use unique prefixes like `zqloc_durban` instead of generic strings like `du` to avoid matching data created by other parallel containers.

### String Length Boundaries
Use deterministic strings like `'a' * 256` instead of `Faker::Lorem.paragraph * 5` to avoid randomly exceeding DB column limits (e.g., 255 chars).

---
