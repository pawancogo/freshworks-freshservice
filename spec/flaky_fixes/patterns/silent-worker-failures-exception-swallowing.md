# Silent Worker Failures (Exception Swallowing)
**Symptom**: A Sidekiq worker test fails a downstream assertion (e.g. `expect(1).to eql(2)`) because the worker silently aborted in the background. Exception handlers in the worker catch the error and merely log it instead of raising.

**Diagnosis**:
```ruby
# Temporarily stub the logger to see what's actually failing in the worker:
allow(Result::ErrorHandler).to receive(:call) { |e, *args| puts "WORKER ERROR: #{e.message}\n#{e.backtrace.first(10).join("\n")}" }
```

**Before:**
```ruby
it 'generates a note' do
  expect {
    DocumentGenerator::Ticket::AutoGenerationWorker.new.perform(123)
  }.to change(Helpdesk::Note, :count).by(1)
  # Fails: expected Note count to change by 1, but was 0
end
```

**After:**
```ruby
it 'generates a note' do
  # The worker uses BaseRedis.with_lock, which was failing silently
  allow(BaseRedis).to receive(:with_lock).and_yield
  
  expect {
    DocumentGenerator::Ticket::AutoGenerationWorker.new.perform(123)
  }.to change(Helpdesk::Note, :count).by(1)
end
```

**Why**: Code designed to swallow exceptions in production (to avoid retries on unrecoverable errors) hides the root cause in tests. Explicitly mocking the failing dependency (like Redis locks) allows the worker logic to execute.

---
