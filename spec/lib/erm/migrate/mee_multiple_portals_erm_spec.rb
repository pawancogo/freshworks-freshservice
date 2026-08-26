# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::MeeMultiplePortalsErm, type: :unit do

  describe '.post_execute!' do
    let(:account) { @account }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when Account.current is nil' do
      before { allow(Account).to receive(:current).and_return(nil) }

      it 'returns true without running migration' do
        expect(described_class.post_execute!).to be true
      end
    end

    context 'when account has portals' do
      let(:portal) { instance_double(Portal, update_columns: true) }
      let(:account_additional_settings) do
        instance_double(AccountAdditionalSettings, additional_settings: { change_request_group_ids: [10, 11] })
      end

      before do
        allow(account).to receive(:portals).and_return([portal])
        allow(account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
        allow(account).to receive(:features_included?).and_return(false)
        %i[signup_link anonymous_tickets open_solutions auto_suggest_solutions portal_requester_search request_for_change].each do |feature|
          allow(account).to receive(:features_included?).with(feature).and_return(feature == :open_solutions)
        end
      end

      it 'migrates account-level config to each portal via update_columns' do
        expect(portal).to receive(:update_columns).with(
          configs: hash_including(
            signup_link: false,
            anonymous_tickets: false,
            open_solutions: true,
            auto_suggest_solutions: false,
            portal_requester_search: false,
            request_for_change: false,
            change_request_group_ids: [10, 11]
          )
        )

        expect(described_class.post_execute!).to be true
      end

      it 'returns true on success' do
        allow(portal).to receive(:update_columns)

        expect(described_class.post_execute!).to be true
      end
    end

    context 'when account has multiple portals' do
      let(:portal1) { instance_double(Portal, update_columns: true) }
      let(:portal2) { instance_double(Portal, update_columns: true) }
      let(:account_additional_settings) do
        instance_double(AccountAdditionalSettings, additional_settings: { change_request_group_ids: [] })
      end

      before do
        allow(account).to receive(:portals).and_return([portal1, portal2])
        allow(account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
        allow(account).to receive(:features_included?).and_return(false)
      end

      it 'migrates config to all portals via update_columns' do
        expect(portal1).to receive(:update_columns)
        expect(portal2).to receive(:update_columns)

        expect(described_class.post_execute!).to be true
      end
    end

    context 'when change_request_group_ids is missing in account_additional_settings' do
      let(:portal) { instance_double(Portal, update_columns: true) }
      let(:account_additional_settings) do
        instance_double(AccountAdditionalSettings, additional_settings: {})
      end

      before do
        allow(account).to receive(:portals).and_return([portal])
        allow(account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
        allow(account).to receive(:features_included?).and_return(false)
      end

      it 'sets change_request_group_ids to empty array' do
        expect(portal).to receive(:update_columns).with(configs: hash_including(change_request_group_ids: []))

        described_class.post_execute!
      end
    end

    it 'handles migration errors gracefully and logs them' do
      allow(account).to receive(:portals).and_raise(StandardError.new('Database error'))
      expect(Rails.logger).to receive(:error).with(/\[MeeMultiplePortalsErm\] Account-level config → portal config migration failed for account/)

      expect(described_class.post_execute!).to be false
    end

    context 'with real account and portal (no stubbing of migration internals)' do
      it 'updates portal configs with account-level feature flags and change_request_group_ids' do
        @account.make_current
        portal = @account.portals.first
        skip 'Account has no portals' unless portal

        # Set known change_request_group_ids so we can assert on it
        settings = @account.account_additional_settings
        settings.additional_settings ||= {}
        settings.additional_settings[:change_request_group_ids] = [100, 101]
        settings.save!
        @account.clear_account_additional_settings_from_cache

        expect(described_class.post_execute!).to be true

        portal.reload
        configs = portal.configs.with_indifferent_access

        # All feature keys from migration are present with true or false
        %w[signup_link anonymous_tickets open_solutions auto_suggest_solutions portal_requester_search request_for_change].each do |key|
          expect(configs).to have_key(key)
          expect(configs[key]).to be_in([true, false])
        end
        # change_request_group_ids matches what we set on account
        expect(configs['change_request_group_ids']).to eq([100, 101])
      end
    end
  end
end
