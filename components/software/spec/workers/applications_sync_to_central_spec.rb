# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::ApplicationsSyncToCentral do
  it 'should enqueue applications sync worker for valid account' do
    BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)
    expect(SidekiqWorker).to receive(:enqueue).with(Software::CmdbApplicationsSync, { account_id: @account.id }).once
    Software::ApplicationsSyncToCentral.new.perform({})
  ensure
    BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
  end

  it 'should not enqueue applications sync worker and remove account_id from redis key for suspended account' do
    BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)
    allow_any_instance_of(ShardMapping).to receive(:ok?).and_return(false)
    expect(SidekiqWorker).to receive(:enqueue).with(Software::CmdbApplicationsSync, { account_id: @account.id }).never
    Software::ApplicationsSyncToCentral.new.perform({})

    expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(false)
  ensure
    BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
  end

  it 'should not enqueue applications sync worker and remove account_id from redis key for destroyed account' do
    BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)
    allow(ShardMapping).to receive(:lookup_with_account_id).and_return(nil)
    expect(SidekiqWorker).to receive(:enqueue).with(Software::CmdbApplicationsSync, { account_id: @account.id }).never
    Software::ApplicationsSyncToCentral.new.perform({})

    expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(false)
  ensure
    BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
  end
end
