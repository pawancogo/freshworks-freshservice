# Order-Dependent Dynamic Mocking

**Symptom**: Hardcoding `.first` or `.last` on query results in mocks instead of querying by a specific attribute makes the test order-dependent if the database returns rows in a different order.

**Anti-Pattern:**
```ruby
# BAD: Assumes order of DB return
allow(Model).to receive(:find).and_return(Model.all.first)
```

**Correct Approach:**
```ruby
# GOOD: Query by specific attribute
allow(Model).to receive(:find).and_return(Model.find_by(name: 'expected'))
```

**Why**: Database queries without an explicit `ORDER BY` clause do not guarantee order. Relying on `.first` or `.last` can cause intermittent failures when the DB returns records in a different sequence.