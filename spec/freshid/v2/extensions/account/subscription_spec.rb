# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::Account::Subscription do
  include_context 'extension sync setup'

  let(:context) { { account: { organisation_domain: account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      allow(subscription).to receive(:account).and_return(account)
      allow(account).to receive(:previous_changes).and_return({})
      expected_meta = {
        account: {
          full_domain: account.full_domain,
          organisation_domain: account.organisation_domain
        }
      }
      expect(subject.meta(subscription)).to eq(expected_meta)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      allow(subscription).to receive(:account).and_return(account)
      expected_payload = {
        domain: system_user.account.full_domain,
        name: system_user.account.name,
        external_id: system_user.account.id.to_s,
        time_zone: system_user.account.time_zone,
        account_extensions: {
          subscription_state: system_user.account.subscription.state,
          subscription_plan_id: system_user.account.subscription.subscription_plan_id,
          external_domain: system_user.account.full_domain,
          helpdesk_name: system_user.account.helpdesk_name
        }
      }
      expect(subject.payload(subscription)).to eq(expected_payload)
    end
  end

  describe '.sync?' do
    it 'returns true if there are changes in CHANGE_SET_LIST' do
      allow(subscription).to receive(:previous_changes).and_return({ 'state' => %w[trial active] })
      expect(subject.sync?(subscription)).to be_truthy
    end

    it 'returns false if there are no changes in CHANGE_SET_LIST' do
      allow(subscription).to receive(:previous_changes).and_return({})
      expect(subject.sync?(subscription)).to be_falsey
    end
  end
end
