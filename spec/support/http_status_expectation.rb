# frozen_string_literal: true

# Lazy failure message for expect(response).to have_http_status(...) — includes numeric status,
# Rack code string, and body (helps debug flaky controller/request specs).
module HttpStatusExpectation
  def http_status_hint(response, expected)
    lambda do
      "expected #{expected.inspect}, was HTTP #{response.status} (#{response.code}); body: #{response.body}"
    end
  end
end

RSpec.configure do |config|
  config.include HttpStatusExpectation
end
