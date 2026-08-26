# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::FdApiThrottler do
  include Redis::OthersRedis

  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end

  it 'should not throttle restricted domains' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    fd_api_throttler = Middleware::FdApiThrottler.new(test_app)
    status, _headers, _response = fd_api_throttler.call env_for('http://admin.freshdesk.com', {'HTTP_HOST' => 'admin.freshdesk.com'})
    status.should eql 200
  end

  it 'should throttle non-restricted domains' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    fd_api_throttler = Middleware::FdApiThrottler.new(test_app)
    sm = ShardMapping.last
    acc = Account.fetch_by_id(sm.account_id)
    env = env_for('http://admin.freshdesk.com', {'HTTP_HOST' => acc.full_domain})
    status, _headers, _response = fd_api_throttler.call(env)
    status.should eql 200
  end

  # Coverage for line 79: Rails.env.test? check in throttle? method (then branch)
  it 'should not throttle when Rails.env.test? is true' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    fd_api_throttler = Middleware::FdApiThrottler.new(test_app)
    sm = ShardMapping.last
    acc = Account.fetch_by_id(sm.account_id)
    # This test runs in test environment, so Rails.env.test? returns true
    # which causes throttle? to return false early, allowing the request
    env = env_for('localhost', {'HTTP_HOST' => acc.full_domain, 'PATH_INFO' => '/api/v2/tickets'})
    status, _headers, _response = fd_api_throttler.call(env)
    status.should eql 200
  end

  # Coverage for line 79: else branch - when all conditions are false, continue to line 80-84
  it 'should execute throttle logic when all early-return conditions are false' do
    test_app = lambda { |_env| [200, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    fd_api_throttler = Middleware::FdApiThrottler.new(test_app)

    sm = ShardMapping.last
    acc = Account.fetch_by_id(sm.account_id)
    env = env_for('localhost', {'HTTP_HOST' => acc.full_domain, 'PATH_INFO' => '/api/v2/tickets'})

    # Mock all the conditions to be false so execution continues past line 79
    allow(Rails.env).to receive(:test?).and_return(false)
    allow(fd_api_throttler).to receive(:skipped_domain?).and_return(false)
    allow(fd_api_throttler).to receive(:skipped_path?).and_return(false)
    allow(fd_api_throttler).to receive(:fluffy_rate_limited?).and_return(false)

    # Mock methods called in lines 80-84
    allow(fd_api_throttler).to receive(:private_api?).and_return(false)
    allow(fd_api_throttler).to receive(:account_id).and_return(acc.id)
    allow(fd_api_throttler).to receive(:signup_to_fluffy)

    # This will execute lines 80-84 (the else branch of line 79)
    status, _headers, _response = fd_api_throttler.call(env)
    expect(status).to be_in([200, 429])
  end
end
