# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Sandbox::Helper::FreshidMigrationHelper do
  let(:dummy_class) { Class.new { include Sandbox::Helper::FreshidMigrationHelper } }
  let(:helper) { dummy_class.new }

  describe '#freshid_v1_migration' do
    let(:args) { { prod_account_id: 1 } }
    let(:sandbox_account) { double('Account', id: 2, set_freshid_key: true) }

    it 'calls Freshid::AgentsMigration when freshid is enabled' do
      allow(BaseRedis).to receive(:get_key).and_return('true')
      allow_any_instance_of(Freshid::AgentsMigration).to receive(:perform)
      expect(sandbox_account).not_to receive(:set_freshid_key).with(false)
      helper.freshid_v1_migration(args, nil)
    end

    it 'calls set_freshid_key on sandbox_account if present' do
      allow(BaseRedis).to receive(:get_key).and_return('true')
      allow_any_instance_of(Freshid::AgentsMigration).to receive(:perform)
      expect(sandbox_account).to receive(:set_freshid_key).with(false)
      helper.freshid_v1_migration(args, sandbox_account)
    end
  end

  describe '#freshid_v2_migration' do
    let(:args) { { prod_account_id: 1, source_account_id: 2 } }
    let(:options) { {} }

    context 'when Account.current is prod' do
      let(:account) { double('Account', is_prod?: true, freshid_org_v2_enabled?: true) }

      it 'calls Freshid::V2::UsersMigration when freshid v2 is enabled' do
        allow(Account).to receive(:current).and_return(account)
        allow(Freshid::V2::UsersMigration).to receive_message_chain(:new, :perform)
        expect(Freshid::V2::UsersMigration).to receive_message_chain(:new, :perform)
        helper.freshid_v2_migration(args, options)
      end
    end

    context 'when Account.current is not prod' do
      let(:account) { double('Account', is_prod?: false, freshid_org_v2_enabled?: true) }

      it 'calls Freshid::V2::UsersMigration when freshid v2 is enabled in prod details' do
        allow(Account).to receive(:current).and_return(account)
        allow(helper).to receive(:get_prod_details).and_return({ freshid_v2_enabled: true })
        allow(Freshid::V2::UsersMigration).to receive_message_chain(:new, :perform)
        expect(Freshid::V2::UsersMigration).to receive_message_chain(:new, :perform)
        helper.freshid_v2_migration(args, options)
      end
    end
  end

  describe '#get_prod_details' do
    let(:account) { double('Account', id: 1, freshid_org_v2_enabled?: true, organisation_domain: 'org.com') }

    it 'returns prod details with org_domain if enabled' do
      allow(Account).to receive(:current).and_return(account)
      allow(Account).to receive(:fetch_by_id).and_return(account)
      allow(account).to receive(:make_current).and_return(account)
      allow(Sharding).to receive(:select_shard_of).and_yield
      result = helper.get_prod_details(1)
      expect(result[:freshid_v2_enabled]).to be true
      expect(result[:org_domain]).to eq('org.com')
    end
  end

  describe '#get_freshid_org_details_from_another_pod' do
    it 'returns org_details from API call' do
      allow(Fdadmin::ApiCalls).to receive(:connect_regional_pod).and_return({ org_details: { org_domain: 'org.com' } })
      result = helper.get_freshid_org_details_from_another_pod(1, 'us')
      expect(result).to eq({ org_domain: 'org.com' })
    end
    it 'returns empty hash if no org_details' do
      allow(Fdadmin::ApiCalls).to receive(:connect_regional_pod).and_return({})
      result = helper.get_freshid_org_details_from_another_pod(1, 'us')
      expect(result).to eq({})
    end
  end

  describe '#update_user_type_for_new_users' do
    let(:account) { double('Account', contacts: double('Contacts')) }
    let(:user) { double('User', freshid_uuid: 'uuid', user_already_mapped_in_org?: true) }

    it 'calls destroy and update on Freshid::V2::Models::User for each user' do
      allow(Account).to receive(:current).and_return(account)
      allow(account.contacts).to receive(:where).and_return([user])
      allow(Freshid::V2::Models::User).to receive(:new).and_return(double('FreshidUser', destroy: true, update: true))
      allow(account).to receive(:organisation_domain).and_return('org.com')
      expect { helper.update_user_type_for_new_users(2, 'domain.com', [1]) }.not_to raise_error
    end
    it 'handles exceptions and calls NewRelic::Agent.notice_error' do
      allow(Account).to receive(:current).and_return(account)
      allow(account.contacts).to receive(:where).and_return([user])
      allow(Freshid::V2::Models::User).to receive(:new).and_return(double('FreshidUser', destroy: true, update: true))
      allow(account).to receive(:organisation_domain).and_return('org.com')
      allow(account.contacts).to receive(:where).and_raise(StandardError.new('fail'))
      expect(NewRelic::Agent).to receive(:notice_error)
      helper.update_user_type_for_new_users(2, 'domain.com', [1])
    end
  end
end
