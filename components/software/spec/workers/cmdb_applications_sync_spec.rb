# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::CmdbApplicationsSync do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper
  include Software::ApplicationsTestHelper
  include Software::ApplicationInstallationsTestHelper

  before do
    remove_total_asset_key(@account)
    @account.reload
  end

  it 'should return success when every relationship creation succeeds' do
    @account
    Sidekiq::Testing.inline! do
      apps = []
      Cmdb::Application.update_all(is_synced_to_central: true)
      apps << create_cmdb_application({ is_synced_to_central: false })
      apps << create_cmdb_application
      apps << create_cmdb_application({ is_synced_to_central: false })
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)

      # expect_any_instance_of(Cmdb::Application).to receive(:push_to_central_v2).twice
      Software::CmdbApplicationsSync.new.perform({account_id: @account.id})

      expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(false)
      expect(Cmdb::Application.where(is_synced_to_central: false).size).to be_eql(0)
    ensure
      BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
    end
  end

  it 'should sync CmdbApplication install_count' do
    @account
    Sidekiq::Testing.inline! do
      apps = []
      Cmdb::Application.update(is_synced_to_central: true)
      (1..3).each do |i|
        app = create_cmdb_application({ is_synced_to_central: false })
        i.times do
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
        end
        apps << app
      end
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)
      Software::CmdbApplicationsSync.new.perform({account_id: @account.id})

      expect(BaseRedis.sismember?(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)).to be_eql(false)
      expect(Cmdb::Application.where(is_synced_to_central: false).size).to be_eql(0)
      apps.each do |app|
        app.reload
        expect(app.installations_count).to be_eql(app.application_installations.count)
      end
    ensure
      apps.each { |app| app.delete }
      BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
    end
  end

end
