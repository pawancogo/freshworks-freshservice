# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MajorIncidentFeature, type: :model do

  context 'on feature create' do
    describe '#validate_active_subscription' do
      context 'when feature is being seeded for a old account' do
        it 'does not add an error' do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.destroy
          @account.features.reload
          major_incident_feature = @account.features.major_incident.create
          expect(major_incident_feature.errors).to be_empty
          @account.features.major_incident.destroy
        end
      end
    end

    describe '#seed_fixture' do
      it 'enqueues the MajorIncidentFixtureWorker' do
        allow_any_instance_of(MajorIncidentFeature).to receive(:push_to_central_v2?).and_return(false)
        expect(SidekiqWorker).to receive(:enqueue).with(Ticket::MajorIncidentFixtureWorker, {})
        major_incident_feature = MajorIncidentFeature.new
        major_incident_feature.run_callbacks(:commit) do
          major_incident_feature.send(:seed_fixture)
        end
      end
    end

    describe '#enable_frontend_flags' do
      before_all do
        @account.features.reload
        @account.features.major_incident.destroy
        @account.features.reload
        @account.features.major_incident.create
      end

      it 'enables zoom_integration flag for the account' do
        expect(@account.zoom_integration?).to be_truthy
      end
    end

    describe '#clear_mi_feature_from_cache' do
      it 'feature should be available in cache after feature create' do
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
        end
        expect(@account.features_included?(:major_incident)).to be_truthy
        @account.features.major_incident.destroy
      end
    end

    it 'redis remove_data_drop_key and mi_ticket_key should not be available' do
      @account.features.major_incident.destroy
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.features.major_incident.create
      end
      expect(BaseRedis.sorted_key_exists(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, @account.id)).to be_falsey
      expect(BaseRedis.get_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, @account.id))).to be_nil
      @account.features.major_incident.destroy
    end

    context '#post_trigger_signup_callbacks' do
      it 'Should enable frontend flags' do
        expect_any_instance_of(MajorIncidentFeature).to receive(:enable_frontend_flags).and_call_original
        described_class.new.trigger_post_signup_callbacks
        additional_settings_flags = @account.account_additional_settings.flags
        expect(additional_settings_flags['zoom_integration']).to eq(true)
      end
    end
  end

  context 'on feature destroy' do
    describe '#clear_frontend_flags' do
      it 'clears zoom_integration flag for the account' do
        @account.features.major_incident.destroy
        expect(@account.zoom_integration?).to be_falsey
      end
    end

    describe '#clear_mi_feature_from_cache' do
      it 'feature should be available in cache after feature create' do
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
        end
        expect(@account.features_included?(:major_incident)).to be_truthy
        @account.features.major_incident.destroy
      end
    end

    describe '#process_downgrade' do
      it 'should enqueue downgrade worker' do
        allow_any_instance_of(MajorIncidentFeature).to receive(:push_to_central_v2?).and_return(false)
        expect(SidekiqWorker).to receive(:enqueue).with(Ticket::MajorIncidentDowngradeWorker, {})
        major_incident_feature = MajorIncidentFeature.new
        major_incident_feature.run_callbacks(:commit) do
          major_incident_feature.send(:process_downgrade)
        end
      end
    end
  end
end
