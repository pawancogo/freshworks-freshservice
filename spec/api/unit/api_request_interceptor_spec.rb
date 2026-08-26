require 'spec_helper'
RSpec.describe Middleware::ApiRequestInterceptor do
  include(JsonPattern)
  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end
  it "catch json parse errors for json content type" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    expect(api_request_interceptor.instance_variable_get(:@app)).to receive(:call).and_raise(MultiJson::ParseError.build(MultiJson::ParseError.new, StringIO.new("{\"dfdfdd\"}")), "message")
    status, headers, response = api_request_interceptor.call(env_for("http://localhost.freshpo.com/api/v2/discussions/categories", "HTTP_HOST" => "localhost.freshpo.com", "CONTENT-TYPE" => "application/json"))
    expect(status).to(eq(400))
    expect(["Content-Type"].all? { |key| headers.key?(key) }).to(eq(true))
  end
  it "catch json parse errors for others" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    expect(api_request_interceptor.instance_variable_get(:@app)).to receive(:call).and_raise(MultiJson::ParseError, "message")
    expect do
      api_request_interceptor.call(env_for("http://localhost.freshpo.com/discussions/categories.json", "HTTP_HOST" => "localhost.freshpo.com"))
    end.to(raise_error(MultiJson::ParseError))
  end
  it "catch json parse errors for older version" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    expect(api_request_interceptor.instance_variable_get(:@app)).to receive(:call).and_raise(MultiJson::ParseError, "message")
    expect do
      api_request_interceptor.call(env_for("http://localhost.freshpo.com/discussions/categories", "HTTP_HOST" => "localhost.freshpo.com", "CONTENT-TYPE" => "application/json"))
    end.to(raise_error(MultiJson::ParseError))
  end
  it "catch json parse errors valid" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    allow(api_request_interceptor).to(receive(:call).and_return([200, { "HTTP_HOST" => "localhost" }, ["OK"]]))
    expect do
      api_request_interceptor.call(env_for("http://localhost.freshpo.com/api/v2/discussions/categories", "HTTP_HOST" => "localhost.freshpo.com"))
    end.to_not(raise_error)
  end
  it "invalid encoding error" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    expect(api_request_interceptor.instance_variable_get(:@app)).to receive(:call).and_raise(ArgumentError.new("invalid %-encoding (%dfdgdgg)"))
    status, headers, response = api_request_interceptor.call(env_for("http://localhost.freshpo.com/api/v2/discussions/categories?email=invalid_error", "HTTP_HOST" => "localhost.freshpo.com", "CONTENT-TYPE" => "application/json"))
    expect(status).to(eq(400))
  end
  it 'catch bad request error and respond with 400' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_request_interceptor = Middleware::ApiRequestInterceptor.new(test_app)
    expect(api_request_interceptor.instance_variable_get(:@app)).to receive(:call).and_raise(ActionController::BadRequest.new())
    status, _headers, _response = api_request_interceptor.call(env_for('http://localhost.freshpo.com/api/v2/discussions/categories?email=invalid_error', 'HTTP_HOST' => 'localhost.freshpo.com', 'CONTENT-TYPE' => 'application/json'))
    expect(status).to(eq(400))
  end
end
