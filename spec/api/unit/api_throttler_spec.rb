require 'spec_helper'
RSpec.describe Middleware::ApiThrottler do
  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end

  it "api throttler for json response with content type" do
    test_app = -> (env) { [200, { "HTTP_HOST" => "localhost" }, ["OK"]] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, headers, response = api_throttler.call(env_for("http://localhost.freshpo.com/discussions/categories", "REQUEST_URI" => "http://localhost.freshpo.com/discussions/categories", "HTTP_USER_AGENT" => "curl/7.43.0", "HTTP_HOST" => "localhost.freshpo.com", "CONTENT_TYPE" => "application/json"))
    expect(status).to(eq(200))
    expect(response).to_not(be_nil)
  end

  it 'should throw error if .xml is added to path' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, _, response = api_throttler.call(env_for('http://localhost.freshpo.com/discussions/categories.xml', 'REQUEST_URI' => 'http://localhost.freshpo.com/discussions/categories.xml', 'HTTP_USER_AGENT' => 'curl/7.43.0', 'HTTP_HOST' => 'localhost.freshpo.com'))
    expect(status).to eq(400)
    expect(response[0]).to include('Currently XML is not available')
  end

  it 'should throw error if .xml is added to path along with query param' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, _, response = api_throttler.call(env_for('http://localhost.freshpo.com/discussions/categories.xml?category=books', 'REQUEST_URI' => 'http://localhost.freshpo.com/discussions/categories.xml?category=books', 'HTTP_USER_AGENT' => 'curl/7.43.0', 'HTTP_HOST' => 'localhost.freshpo.com'))
    expect(status).to eq(400)
    expect(response[0]).to include('Currently XML is not available')
  end

  it 'should not throw error if .xml is in query params value' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, _, response = api_throttler.call(env_for('http://localhost.freshpo.com/discussions/categories?category=books.xml', 'REQUEST_URI' => 'http://localhost.freshpo.com/discussions/categories?category=books.xml', 'HTTP_USER_AGENT' => 'curl/7.43.0', 'HTTP_HOST' => 'localhost.freshpo.com'))
    expect(status).to(eq(200))
    expect(response).to_not(be_nil)
  end

  it 'should throw error if format is xml' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, _, response = api_throttler.call(env_for('http://localhost.freshpo.com/discussions/categories?format=xml', 'REQUEST_URI' => 'http://localhost.freshpo.com/discussions/categories?format=xml', 'HTTP_USER_AGENT' => 'curl/7.43.0', 'HTTP_HOST' => 'localhost.freshpo.com'))
    expect(status).to eq(400)
    expect(response[0]).to include('Currently XML is not available')
  end

  it 'should throw error if format is xml' do
    test_app = -> (_env) { [200, { 'HTTP_HOST' => 'localhost' }, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to(receive(:allowed?).and_return(true))
    status, _, response = api_throttler.call(env_for('http://localhost.freshpo.com/discussions/categories#documentation.xml', 'REQUEST_URI' => 'http://localhost.freshpo.com/discussions/categories#documentation.xml', 'HTTP_USER_AGENT' => 'curl/7.43.0', 'HTTP_HOST' => 'localhost.freshpo.com'))
    expect(status).to eq(200)
    expect(response).to_not(be_nil)
  end
end
