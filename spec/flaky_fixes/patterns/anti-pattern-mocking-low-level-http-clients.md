# Anti-Pattern: Mocking Low-Level HTTP Clients for Domain Logic

**Symptom**: Fixing or writing tests for domain operations that make HTTP requests.

**Anti-Pattern:**
```ruby
# BAD: Mocking implementation details
allow(RestClient::Request).to receive(:execute).and_return(response)
```

**Why it's bad**: 
This masks the actual service flow and binds the test to an implementation detail (the specific HTTP client library). If the library changes, the test breaks even if the domain logic is correct.

**Correct Approach:**
```ruby
# GOOD: Mock the domain service or use WebMock
allow(DomainService).to receive(:call).and_return(response)
# OR
stub_request(:post, "https://api.example.com/endpoint").to_return(status: 200, body: "{}")
```
