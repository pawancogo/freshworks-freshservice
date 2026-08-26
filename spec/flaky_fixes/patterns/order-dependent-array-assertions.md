# Order-Dependent Array Assertions

**Symptom**: `eq([13, 14])` fails when the database returns rows in a different order.

**Anti-Pattern:**
```ruby
# BAD: Assumes order of DB return
expect(actual_impacts).to eq([13, 14])
```

**Correct Approach:**
```ruby
# GOOD: Order-independent comparison
expect(actual_impacts).to match_array([13, 14])
# OR
expect(actual_impacts.sort).to eq([13, 14])
```

**Why**: Database queries without an explicit `ORDER BY` clause do not guarantee order. Relying on `eq` for array comparison makes the test brittle. `match_array` or `.sort` ensures the elements are the same regardless of order.