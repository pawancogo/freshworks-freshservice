# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FeatureManagement::AccountSyncService, type: :service do
  let(:args) { { account_id: @account.id, action: action } }
  let(:service) { described_class.new(args) }
  let(:subscripton_plan) { @account.subscription_from_cache.plan_name.downcase }
  let(:subscription_status) { @account.subscription_from_cache.state }

  describe '#call' do
    context 'when action is create' do
      let(:action) { :create }

      it 'creates an account' do
        expect(FeatureManagement::Api::Account).to receive(:create).with(
          account_id: @account.id,
          collections: nil,
          attributes: { subscription_plan: subscripton_plan, subscription_status: subscription_status }
        )
        expect(service).to receive(:seed_flags)

        service.call
      end
    end

    context 'when action is update' do
      let(:action) { :update }

      it 'updates the account' do
        expect(FeatureManagement::Api::Account).to receive(:update).with(
          account_id: @account.id,
          attributes: { subscription_plan: subscripton_plan, subscription_status: subscription_status }
        )

        service.call
      end
    end

    context 'when action is destroy' do
      let(:action) { :destroy }

      it 'destroys the account' do
        expect(FeatureManagement::Api::Account).to receive(:delete).with(account_id: args[:account_id])

        service.call
      end
    end
  end

  describe '#seed_flags' do
    let(:action) { :create }
    let(:flags) { %w[feature1 feature2] }

    before do
      allow(service).to receive(:feature_management_flags).and_return(flags)
    end

    it 'seeds the flags for the account' do
      flags.each do |flag|
        expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(
          account_id: @account.id,
          feature_name: flag,
          enabled: true
        )
      end
      service.send(:seed_flags)
    end
  end

  describe '#feature_management_flags' do
    let(:action) { :create }
    let(:temporary_features) do
      {
        feature_with_fm_owner_enabled: {
          'display_name' => 'Feature With FM Owner Enabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:feature_management, :freshservice]
        },
        feature_with_fm_owner_disabled: {
          'display_name' => 'Feature With FM Owner Disabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:feature_management, :freshservice]
        },
        feature_without_fm_owner: {
          'display_name' => 'Feature Without FM Owner',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshservice, :other_team]
        },
        another_feature_with_fm_owner_enabled: {
          'display_name' => 'Another Feature With FM Owner Enabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:feature_management]
        }
      }
    end

    before do
      allow(Erm.config).to receive(:temporary_features).and_return(temporary_features)
    end

    context 'when feature has feature_management owner and is enabled for new signups' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fm_owner_enabled, @account.mode, false).and_return(true)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fm_owner_disabled, @account.mode, false).and_return(false)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_without_fm_owner, @account.mode, false).and_return(true)
        allow(Erm).to receive(:enable_for_new_signups?).with(:another_feature_with_fm_owner_enabled, @account.mode, false).and_return(true)
      end

      it 'returns only features with feature_management owner that are enabled for new signups' do
        result = service.send(:feature_management_flags)
        expect(result).to contain_exactly(:feature_with_fm_owner_enabled, :another_feature_with_fm_owner_enabled)
      end
    end

    context 'when feature has feature_management owner but is not enabled for new signups' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).and_return(false)
      end

      it 'returns empty array' do
        result = service.send(:feature_management_flags)
        expect(result).to be_empty
      end
    end

    context 'when feature does not have feature_management owner' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).and_return(true)
        allow(Erm.config).to receive(:temporary_features).and_return({
          feature_without_fm_owner: {
            'owners' => [:freshservice, :other_team]
          }
        })
      end

      it 'returns empty array' do
        result = service.send(:feature_management_flags)
        expect(result).to be_empty
      end
    end

    context 'when no features match both conditions' do
      before do
        allow(Erm.config).to receive(:temporary_features).and_return({
          feature_with_fm_owner_disabled: {
            'owners' => [:feature_management]
          },
          feature_without_fm_owner_enabled: {
            'owners' => [:freshservice]
          }
        })
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fm_owner_disabled, @account.mode, false).and_return(false)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_without_fm_owner_enabled, @account.mode, false).and_return(true)
      end

      it 'returns empty array' do
        result = service.send(:feature_management_flags)
        expect(result).to be_empty
      end
    end
  end

  describe '#sync_sandbox_account' do
    let(:action) { :sync_sandbox_account }
    let(:sandbox_flags) { %i[ocs_ep_retrigger] }
    let(:temporary_features) do
      { "ocs_ep_retrigger": {
          'display_name' => 'OCS EP Retrigger',
          'description' => 'OCS EP Retrigger',
          'release_tag' => 'Sep_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshservice, :feature_management]
        }
      }
    end

    it 'overrides the sandbox flags for the account' do
      allow_any_instance_of(Account).to receive(:account_additional_settings).and_return(double(flags: sandbox_flags))
      allow(Erm.config).to receive(:temporary_features).and_return(temporary_features)
      expect(FeatureManagement::Api::AccountFeatures).to receive(:override_feature).with(account_id: @account.id, feature_name: sandbox_flags.first, enabled: true )
      service.send(:sync_sandbox_account)
    end
  end
end
