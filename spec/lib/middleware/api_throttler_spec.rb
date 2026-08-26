# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Middleware::ApiThrottler do
  include Redis::OthersRedis

  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts).merge({"REQUEST_URI": url}.with_indifferent_access)
  end

  # it 'should not throttle restricted domains' do
  #   test_app = lambda { |env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
  #   api_throttler = Middleware::ApiThrottler.new(test_app)
  #   status, headers, response = api_throttler.call env_for('http://admin.freshdesk.com', {'HTTP_HOST' => 'admin.freshdesk.com'})
  #   status.should eql 200
  # end

  # it 'should allow api request and increment current request count in redis' do
  #   key = Redis::RedisKeys.key(:api_throttler, @account.full_domain)
  #   remove_others_redis_key key
  #   test_app = lambda { |env| [200, {'HTTP_HOST' => 'freshdesk'}, ['OK']] }
  #   api_throttler = Middleware::ApiThrottler.new(test_app)
  #   status, headers, response = api_throttler.call env_for('http://freshservice.freshdesk.com',
  #     { 'HTTP_HOST' => 'freshservice.freshdesk.com', 'CONTENT_TYPE' => 'application/json' })
  #   get_others_redis_key(key).to_i.should >= 1
  #   status.should eql 200
  # end

  # it 'should not allow api request if request count exceeds 1000' do
  #   key = Redis::RedisKeys.key(:api_throttler, @account.full_domain)
  #   remove_others_redis_key key
  #   set_others_redis_key key, 2000
  #   test_app = lambda { |env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
  #   api_throttler = Middleware::ApiThrottler.new(test_app)
  #   status, headers, response = api_throttler.call env_for('http://admin.freshdesk.com',
  #     { 'HTTP_HOST' => @account.full_domain, 'CONTENT_TYPE' => 'application/json' })
  #   status.should eql 403
  # end

  it 'should allow api request and increment current request count in redis ' do
    host = 'freshdesk.freshservice.com'
    test_app = lambda { |_env| [200, {'HTTP_HOST' => host.split('.').first}, ['OK']] }
    key = Redis::RedisKeys.key(:api_throttler, host)
    remove_others_redis_key key
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(ShardMapping).to receive(:lookup_with_domain).and_return(ShardMapping.first)
    allow_any_instance_of(Middleware::ApiThrottler).to receive(:by_pass_throttle?).and_return(false)
    status, _headers, _response = api_throttler.call env_for("http://#{host}", {'HTTP_HOST' => host })
    get_others_redis_key(key).to_i.should >= 1
    status.should eql 200
  end

  it 'should decode registration key for discovery agent when coming through discovery domain' do
    host = 'discovery-us.freshservice.com'
    test_app = lambda { |_env| [200, {'HTTP_HOST' => host.split('.').first}, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow_any_instance_of(Middleware::ApiThrottler).to receive(:by_pass_throttle?).and_return(true)
    status, _headers, _response = api_throttler.call env_for("http://#{host}", {'HTTP_HOST' => host, 'HTTP_USER_AGENT' => 'FreshServiceAgent', 'HTTP_REGISTRATIONKEY' => @account.registration_key(:agent, 'windows'), 'HTTP_AGENTVERSION' => '3.0.0' })
    status.should eql 200
  end

  it 'should decode registration key for discovery probe when coming through discovery domain' do
    host = 'discovery-us.freshservice.com'
    test_app = lambda { |_env| [200, {'HTTP_HOST' => host.split('.').first}, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow_any_instance_of(Middleware::ApiThrottler).to receive(:by_pass_throttle?).and_return(true)
    status, _headers, _response = api_throttler.call env_for("http://#{host}", {'HTTP_HOST' => host, 'HTTP_USER_AGENT' => 'FreshServiceProbe', 'HTTP_REGISTRATIONKEY' => @account.registration_key(:probe, 'windows'), 'HTTP_AGENTVERSION' => '5.0.0' })
    status.should eql 200
  end

  it 'should log error while decoding registration key for discovery tool when coming through discovery domain' do
    host = 'discovery-us.freshservice.com'
    test_app = lambda { |_env| [200, {'HTTP_HOST' => host.split('.').first}, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    error_msg = "Error while decoding JWT token through Discovery domain - undefined method '+' for nil"
    expect(Rails.logger).to receive(:error).with(error_msg)
    allow_any_instance_of(Middleware::ApiThrottler).to receive(:by_pass_throttle?).and_return(true)
    status, _headers, _response = api_throttler.call env_for("http://#{host}", {'HTTP_HOST' => host, 'HTTP_USER_AGENT' => 'FreshServiceAgent', 'HTTP_REGISTRATIONKEY' => 'kajfnvkajfvokfanbovjf', 'HTTP_AGENTVERSION' => '3.0.0' })
    status.should eql 200
  end

  it 'should return success false while finding faulty version headers for discovery tools when coming through discovery domain' do
    host = 'discovery-us.freshservice.com'
    test_app = lambda { |_env| [200, {'HTTP_HOST' => host.split('.').first}, ['OK']] }
    api_throttler = Middleware::ApiThrottler.new(test_app)
    allow(api_throttler).to receive(:by_pass_throttle?).and_return(true)
    status, _headers, response = api_throttler.call env_for("http://#{host}", {'HTTP_HOST' => host, 'HTTP_USER_AGENT' => 'FreshServiceAgent', 'HTTP_REGISTRATIONKEY' => @account.registration_key(:probe, 'windows'), 'HTTP_AGENTVERSION' => ': )' })
    json_response = JSON.parse(response.first)
    expect(json_response['success']).to be_eql false
    expect(json_response['errors']).to be_eql 'Your account has been suspended. Please contact your account administrator'
    expect(status).to be_eql 200
  end

end
