# Additional Patterns (Quick Reference)
### `instance_double` with Constants

**Contributor**: anupama (f370677, tva_backup)

```ruby
# Before: string bypasses method verification
let(:service) { instance_double('ProxyService') }

# After: constant enables verified doubles
let(:service) { instance_double(ProxyService) }
```

### Account Refresh in `before_all`

**Contributor**: anupama (6afb52a, tva_backup)

```ruby
before_all do
  @account = Account.fetch_by_id(@account.id)
  @account.make_current
  # ... rest of setup
end
```

### Double Stubbing Sequence

**Contributor**: anupama (5e3aa04, tva_backup)

```ruby
# Before: two separate stubs, second overwrites first
allow(service).to receive(:call).and_return(result1)
allow(service).to receive(:call).and_return(result2)

# After: sequential returns from single stub
allow(service).to receive(:call).and_return(result1, result2)
```

### Spy Pattern (expect->allow+have_received)

**Contributor**: anupama (6afb52a, tva_backup)

```ruby
# Before: expectation set before action (brittle ordering)
expect(Rails.logger).to receive(:error).with(/exception/)
Sidekiq::Testing.inline! { put :associate, params: params }

# After: spy pattern (verify after action)
allow(Rails.logger).to receive(:error)
Sidekiq::Testing.inline! { put :associate, params: params }
expect(Rails.logger).to have_received(:error).with(/exception/)
```

### Time Tolerance

**Contributor**: anupama (1ba096c, tva_backup)

```ruby
# Before: exact match fails when "from_now" shifts by milliseconds
expect(time).to be_between(min_time, max_time)

# After: add tolerance for clock drift
expect(time).to be_between(min_time, max_time + 2.seconds)
```

### Order-Independent Array Assertions

**Contributor**: anupama (5e3aa04, tva_backup)

```ruby
# Before: order-dependent
expect(actual_impacts).to eq([13, 14])

# After: order-independent
expect(actual_impacts.sort).to eq([13, 14])
# or
expect(actual_impacts).to match_array([13, 14])
```

### Duplicate Example Name Deduplication

**Contributor**: anupama (24c5855, tva_backup)

```ruby
# Before: duplicate names cause confusion in reporting
it 'does not permit the tags param' do ... end  # in create context
it 'does not permit the tags param' do ... end  # in update context

# After: unique descriptive names
it 'does not permit the tags param on create' do ... end
it 'does not permit the tags param on update' do ... end
```

### `RSpec::Mocks.space.reset_all` in Ensure Block

**Contributor**: anupama (b953be4, tva_backup)

```ruby
config.around(:each) do |example|
  begin
    example.run
  ensure
    RSpec::Mocks.space.reset_all
  end
end
```

Prevents mock/stub state from leaking between examples when an example raises an error before RSpec's normal mock teardown runs.

---
