# frozen_string_literal: true
require 'spec_helper'

RSpec.describe OncallSchedulingFeature do
  include Redis::OthersRedis
  before(:each) do
    ocs_feature = @account.features.oncall_scheduling.destroy
    ocs_feature.run_callbacks(:commit)
    @account.clear_account_features_cache
    @account.reload
  end

  let(:redis_key) { Itil::RedisKeys::ONCALL_SCHEDULING_DATA_DROP }

  context '#create' do
    context 'when the account is active' do
      context 'with redis_key' do
        it 'should enqueue OCS Worker to set active state and removes data retention key' do
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          expect(Ocs::Worker::UpdateAccount).to receive(:update_status).with(@account.id, 'ACTIVE')
          @account.features.oncall_scheduling.create
          expect(BaseRedis.sorted_key_exists(redis_key, @account.id)).to be_falsey
        end
      end

      context 'without redis_key' do
        it 'should not enqueue OCS worker' do
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          expect(Ocs::Worker::UpdateAccount).to receive(:update_status).never
          @account.features.oncall_scheduling.create
        end
      end
    end

    context 'when the account is in trial' do
      context '#post_trigger_signup_callbacks' do
        it 'Should seed data' do
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            expect_any_instance_of(OncallSchedulingFeature).to receive(:seed_data).and_call_original
            described_class.new.trigger_post_signup_callbacks
            job = PopulateWorkspaceData.jobs[0]
            job['args'][0]&.delete('current_user_id')
            expect(job['args'][0]).to eq({ fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: ['10110w_ocs_email_notifications.rb'] }.deep_stringify_keys)
            expect(job['class']).to eq('PopulateWorkspaceData')
          end
        end
      end

      context 'with redis_key' do
        it 'should enqueue OCS Worker to set trial state and removes data retention key' do
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
          expect(Ocs::Worker::UpdateAccount).to receive(:update_status).with(@account.id, 'TRIAL')
          @account.features.oncall_scheduling.create
          expect(BaseRedis.sorted_key_exists(redis_key, @account.id)).to be_falsey
        end
      end

      context 'without redis_key' do
        it 'should not enqueue OCS worker' do
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
          allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
          expect(Ocs::Worker::UpdateAccount).to receive(:update_status).never
          @account.features.oncall_scheduling.create
        end
      end
    end
  end

  context '#destroy' do
    it 'should enqueue OCS Worker to set inactive state' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      ocs_feature = @account.features.oncall_scheduling.create
      ocs_feature.run_callbacks(:commit)
      expect(Ocs::Worker::UpdateAccount).to receive(:update_status).with(@account.id, 'INACTIVE')
      @account.features.oncall_scheduling.destroy
    end
  end

  describe '#enable_ocm_flags_for_new_accounts' do
    let(:service) { described_class.new({}) }

    before do
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
      allow(FeatureManagement::Api::AccountFeatures).to receive(:override_feature)
      allow(Rails.logger).to receive(:error)
      @account.make_current
    end

    context 'when redis key exists for a flag' do
      let(:flag_name) { 'inc_notification_data_migration' }
      let(:redis_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: flag_name } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_return(true)
      end

      it 'overrides the feature flag' do
        expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(
          account_id: @account.id,
          feature_name: flag_name,
          enabled: true
        )
        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when redis key does not exist for a flag' do
      let(:flag_name) { 'denormalized_flow_execution' }
      let(:redis_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: flag_name } }

      it 'does not override the feature flag' do
        expect(FeatureManagement::Api::AccountFeatures).not_to receive(:override_feature)

        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when an error occurs during flag override' do
      let(:flag_name) { 'inc_notification_data_migration' }
      let(:redis_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: flag_name } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(redis_key).and_return(true)
        allow(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).and_raise(StandardError, 'Redis error')
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to enable oncall scheduling feature flags: Redis error/)
        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when both redis keys exist' do
      let(:inc_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'inc_notification_data_migration' } }
      let(:denorm_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'denormalized_flow_execution' } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(inc_flag_key).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with(denorm_flag_key).and_return(true)
      end

      it 'overrides both feature flags' do
        expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(
          account_id: @account.id,
          feature_name: 'inc_notification_data_migration',
          enabled: true)
        expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(
          account_id: @account.id,
          feature_name: 'denormalized_flow_execution',
          enabled: true)
        service.send(:enable_ocm_flags_for_new_accounts)
      end

      it 'logs the initial activity message' do
        expect(Rails.logger).to receive(:info).with("Enabling OCM flags for new accounts #{@account.id}")
        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when only one redis key exists' do
      let(:inc_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'inc_notification_data_migration' } }
      let(:denorm_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'denormalized_flow_execution' } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(inc_flag_key).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with(denorm_flag_key).and_return(false)
      end

      it 'only overrides the feature flag for the existing key' do
        expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(
          account_id: @account.id,
          feature_name: 'inc_notification_data_migration',
          enabled: true
        ).once
        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when neither redis key exists' do
      let(:inc_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'inc_notification_data_migration' } }
      let(:denorm_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'denormalized_flow_execution' } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(inc_flag_key).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with(denorm_flag_key).and_return(false)
      end

      it 'does not override any feature flags' do
        expect(FeatureManagement::Api::AccountFeatures).not_to receive(:override_feature)
        service.send(:enable_ocm_flags_for_new_accounts)
      end

      it 'still logs the initial activity message' do
        expect(Rails.logger).to receive(:info).with("Enabling OCM flags for new accounts #{@account.id}")
        service.send(:enable_ocm_flags_for_new_accounts)
      end
    end

    context 'when feature management API fails for one flag but succeeds for another' do
      let(:inc_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'inc_notification_data_migration' } }
      let(:denorm_flag_key) { Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: 'denormalized_flow_execution' } }

      before do
        allow(BaseRedis).to receive(:key_exists?).with(inc_flag_key).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with(denorm_flag_key).and_return(true)
        call_count = 0
        allow(FeatureManagement::Api::AccountFeatures).to receive(:override_feature) do |args|
          call_count += 1
          raise StandardError, 'First flag failed' if call_count == 1 && args[:feature_name] == 'inc_notification_data_migration'
        end
      end

      it 'logs the error and does not raise exception' do
        expect(Rails.logger).to receive(:error).with(/Failed to enable oncall scheduling feature flags: First flag failed/)
        expect { service.send(:enable_ocm_flags_for_new_accounts) }.not_to raise_error
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'handles the case gracefully and logs error' do
        expect(Rails.logger).to receive(:error).with(/Failed to enable oncall scheduling feature flags:/)
        expect { service.send(:enable_ocm_flags_for_new_accounts) }.not_to raise_error
      end
    end

    context 'integration with trigger_post_signup_callbacks' do
      it 'calls enable_ocm_flags_for_new_accounts when triggered' do
        expect(service).to receive(:seed_data)
        expect(service).to receive(:enable_ocm_flags_for_new_accounts)
        expect(Rails.logger).to receive(:info).with("enable_ocs - trigger_post_signup_callbacks Enabling OCM flags for new accounts #{@account.id}")
        service.trigger_post_signup_callbacks
      end
    end

    context 'integration with enable_ocs callback' do
      let(:redis_key) { Itil::RedisKeys::ONCALL_SCHEDULING_DATA_DROP }
      before do
        allow(BaseRedis).to receive(:remove_others_sorted_key).and_return(true)
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(Ocs::Worker::UpdateAccount).to receive(:update_status)
      end

      it 'calls enable_ocm_flags_for_new_accounts during enable_ocs' do
        service.account = @account
        expect(service).to receive(:enable_ocm_flags_for_new_accounts)
        service.send(:enable_ocs)
      end
    end
  end
end
