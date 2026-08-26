# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::User::SystemUser do
  include_context 'extension sync setup'

  let(:context) { { user: { freshid_uuid: system_user.freshid_uuid }, account: { organisation_domain: system_user.account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      expected_meta = {
        account: {
          full_domain: system_user.account.full_domain,
          organisation_domain: system_user.account.organisation_domain
        },
        user: {
          freshid_uuid: system_user.freshid_uuid
        }
      }
      expect(subject.meta(system_user)).to eq(expected_meta)
    end
  end

  describe '#model' do
    it 'returns a Freshid::V2::Models::Account instance' do
      expect(subject.model).to be_a(Freshid::V2::Models::Account)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      expected_payload = {
        domain: system_user.account.full_domain,
        name: system_user.account.name,
        external_id: system_user.account.id.to_s,
        account_extensions: {
          subscription_state: system_user.account.subscription.state,
          subscription_plan_id: system_user.account.subscription.subscription_plan_id,
          external_domain: system_user.account.full_domain,
          helpdesk_name: system_user.account.helpdesk_name,
          system_user_id: 1
        }
      }
      expect(subject.payload(system_user)).to eq(expected_payload)
    end
  end

  describe '.sync?' do
    it 'returns true if action is create' do
      expect(subject.sync?(system_user, :create)).to be_truthy
    end

    it 'returns true if action is update' do
      expect(subject.sync?(system_user, :update)).to be_falsey
    end
  end

  describe '#update' do
    it 'raises an error if update response is nil' do
      allow_any_instance_of(Freshid::V2::Models::Account).to receive(:update).and_return(nil)
      expect { subject.update({}) }.to raise_error(Freshid::V2::Extensions::FreshidExtensionError, 'Freshid - System user update failed')
    end

    it 'does not raise an error if update response is not nil' do
      allow_any_instance_of(Freshid::V2::Models::Account).to receive(:update).and_return(true)
      expect { subject.update({}) }.not_to raise_error
    end
  end
end
