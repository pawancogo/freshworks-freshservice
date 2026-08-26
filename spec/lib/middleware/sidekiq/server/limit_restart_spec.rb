# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Server::LimitRestart do
  # To-do: Need to remove these cases once Sidekiq-Pro is updated to version 5.2
  include Redis::RedisKeys
  include Redis::OthersRedis

  before(:each) do
    @jid = DateTime.now.to_s
    allow(BaseWorker).to receive(:jid).and_return(@jid)
    @redis_key = Redis::RedisKeys.multi_key(:limit_sidekiq_restart, Account.current&.id, @jid)
  end

  after(:each) do
    remove_others_redis_key(@redis_key)
  end

  it 'should increment redis count when restart_limit is defined' do
    expect { |b| described_class.new.call(BaseWorker, { "restart_limit" => 3 }, :default, &b) }.to yield_control
    expect(get_others_redis_key(@redis_key)).to eq("1")
  end

  it 'should increment redis count when restart_limit is defined and current account is nil' do
    allow(Account).to receive(:current).and_return(nil)
    @redis_key = Redis::RedisKeys.multi_key(:limit_sidekiq_restart, Account.current&.id, @jid)
    expect { |b| described_class.new.call(BaseWorker, { "restart_limit" => 3 }, :default, &b) }.to yield_control
    expect(get_others_redis_key(@redis_key)).to eq("1")
  end

  it 'should not increment redis count when restart_limit is not defined' do
    expect { |b| described_class.new.call(BaseWorker, { }, :default, &b) }.to yield_control
    expect(get_others_redis_key(@redis_key)).to eq(nil)
    remove_others_redis_key(@redis_key)
  end

  it 'should not continue execution if redis count is greater than restart_limit' do
    set_others_redis_key(@redis_key, "4")
    expect { |b| described_class.new.call(BaseWorker, { "restart_limit" => 3 }, :default, &b) }.to raise_exception
    # expect { |b| described_class.new.call(BaseWorker, { "restart_limit" => 3 }, :default, &b) }.not_to yield_control
    expect(get_others_redis_key(@redis_key)).to eq(nil)
  end

  it 'should raise exception if older than termination period' do
    expect { |b| described_class.new.call(BaseWorker, { 'termination_period' => Export::Util::EXPORT_DEFAULT_TERMINATION, 'enqueued_at' => 1.week.ago.to_i }, :default, &b) }.to raise_exception
  end

  it 'should not terminate the job if lesser than termination period' do
    expect { |b| described_class.new.call(BaseWorker, { 'termination_period' => Export::Util::EXPORT_DEFAULT_TERMINATION, 'enqueued_at' => Time.now.to_f }, :default, &b) }.to yield_control
  end

end
