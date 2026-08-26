# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::Account::Account do
  include_context 'extension sync setup'

  let(:context) { { account: { organisation_domain: account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      allow(account).to receive(:previous_changes).and_return({})
      expected_meta = {
        account: {
          full_domain: account.full_domain,
          organisation_domain: account.organisation_domain
        }
      }
      expect(subject.meta(account)).to eq(expected_meta)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      allow(account).to receive(:main_portal_from_cache).and_return(portal)
      expected_payload = {
        domain: system_user.account.full_domain,
        name: system_user.account.name,
        external_id: system_user.account.id.to_s,
        time_zone: system_user.account.time_zone,
        locale: ::User::FRESHID_LANGUAGE_MAPPING_INVERT[portal.language].to_s,
        account_extensions: {
          subscription_state: system_user.account.subscription.state,
          subscription_plan_id: system_user.account.subscription.subscription_plan_id,
          external_domain: system_user.account.full_domain,
          helpdesk_name: system_user.account.helpdesk_name
        }
      }
      expect(subject.payload(account)).to eq(expected_payload)
    end
  end

  describe '#model' do
    it 'returns a Freshid::V2::Models::Account instance' do
      expect(subject.model).to be_a(Freshid::V2::Models::Account)
    end
  end

  describe '.sync?' do
    it 'returns true if action is create' do
      expect(subject.sync?(account, :create)).to be_truthy
    end

    it 'returns true if there are changes in CHANGE_SET_LIST' do
      allow(account).to receive(:previous_changes).and_return({ 'full_domain' => ['lighthouse.freshservice.com', 'lh.freshservice.com'] })
      expect(subject.sync?(account)).to be_truthy
    end

    it 'returns false if there are no changes in CHANGE_SET_LIST' do
      allow(account).to receive(:previous_changes).and_return({})
      expect(subject.sync?(account)).to be_falsey
    end
  end

  describe '#update' do
    it 'raises an error if update response is nil' do
      allow_any_instance_of(Freshid::V2::Models::Account).to receive(:update).and_return(nil)
      expect { subject.update({}) }.to raise_error(Freshid::V2::Extensions::FreshidExtensionError, 'Freshid account update failed')
    end

    it 'does not raise an error if update response is not nil' do
      allow_any_instance_of(Freshid::V2::Models::Account).to receive(:update).and_return(true)
      expect { subject.update({}) }.not_to raise_error
    end
  end
end
