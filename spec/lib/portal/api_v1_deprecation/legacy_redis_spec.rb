# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::ApiV1Deprecation::LegacyRedis do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  describe '#Api V1 Deprecation Legacy Redis' do
    context 'update redis content has v1 api' do
      it 'no action on redis when erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        template = @account.portal_templates.create!({portal_id: 1, header: 'fs.com/itil/problems.json'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).update_api_v1_redis
        expect(BaseRedis.smembers(key)).to be_eql([])
      end

      it 'add redis for pages' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        template = @account.portal_templates.create!({portal_id: 1})
        template.pages.create!({page_type: '1', content: 'fs.com/itil/problems.json'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).update_api_v1_redis
        expect(BaseRedis.smembers(key)[0]).to be_eql("1")
        BaseRedis.srem(key, "1")
      end

      it 'add redis for template' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        template = @account.portal_templates.create!({portal_id: 1, header: 'fs.com/itil/problems.json'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).update_api_v1_redis
        expect(BaseRedis.smembers(key)[0]).to be_eql("header")
        BaseRedis.srem(key, "header")
      end
    end

    context 'update redis has no v1 api' do
      it 'remove redis for pages' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        BaseRedis.sadd(key, "1")
        template = @account.portal_templates.create!({portal_id: 1})
        template.pages.create!({page_type: '1', content: 'fs.com/api/v2/problems'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).update_api_v1_redis
        expect(BaseRedis.smembers(key)).to be_eql([])
      end

      it 'remove redis for template' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        BaseRedis.sadd(key, "header")
        template = @account.portal_templates.create!({portal_id: 1, header: 'fs.com/api/v2/problems'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).update_api_v1_redis
        expect(BaseRedis.smembers(key)).to be_eql([])
      end

      it 'raise error' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        expect(Portal::ApiV1Deprecation::LegacyRedis.new(template: nil).update_api_v1_redis).to be_falsey
      end
    end

    context 'reset redis key' do
      it 'erm enable' do
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        BaseRedis.sadd(key, "header")
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        template = @account.portal_templates.create!({portal_id: 1, header: 'fs.com/itil/problems.json'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).reset_api_v1_redis
        expect(BaseRedis.smembers(key)).to be_eql([])
      end

      it 'erm disable' do
        key = Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: @account.id, portal_id:  1 }
        BaseRedis.sadd(key, "header")
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        template = @account.portal_templates.create!({portal_id: 1, header: 'fs.com/itil/problems.json'})
        Portal::ApiV1Deprecation::LegacyRedis.new(template: template).reset_api_v1_redis
        expect(BaseRedis.smembers(key)).to be_eql(["header"])
        BaseRedis.srem(key, "header")
      end

      it 'raise error' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        expect(Portal::ApiV1Deprecation::LegacyRedis.new(template: nil).reset_api_v1_redis).to be_falsey
      end
    end
  end
end
