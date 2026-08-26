# Class-Level Pollution

**Symptom**: Including modules into `ApplicationController` or other base classes in `before_all` pollutes the class for all subsequent tests.

**Anti-Pattern:**
```ruby
# BAD: Mutates shared class globally
before_all do
  ApplicationController.include(MyTestModule)
end
```

**Correct Approach:**
```ruby
# GOOD: Create an anonymous class
let(:test_controller) do
  Class.new(ApplicationController) do
    include MyTestModule
  end.new
end
```

**Why**: Modifying global classes in test setup affects the entire test suite running in that process. Creating an anonymous class scoped to the example prevents this pollution.