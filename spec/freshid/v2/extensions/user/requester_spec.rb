# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::User::Requester do
  include_context 'extension sync setup'

  let(:context) { { user: { freshid_uuid: requester.freshid_uuid }, account: { organisation_domain: requester.account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      expected_meta = {
        account: {
          full_domain: requester.account.full_domain,
          organisation_domain: requester.account.organisation_domain
        },
        user: {
          freshid_uuid: requester.freshid_uuid
        }
      }
      expect(subject.meta(requester)).to eq(expected_meta)
    end
  end

  describe '#model' do
    it 'returns a Freshid::V2::Models::User instance' do
      expect(subject.model).to be_a(Freshid::V2::Models::User)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      expected_payload = {
      user:{
        account_domain: requester.account.full_domain,
        user_access_type: :IT_REQUESTER
      },
      user_account:{
        account_identifier: requester.account.freshid_account_id.to_s,
        product_user_id: requester.id.to_s,
        user_extensions: {
          helpdesk_agent: 0,
          user_role: 0
        }
       }
      }
      expect(subject.payload(requester)).to eq(expected_payload)
    end

    it 'returns the access type for occasional agent' do
      allow(occasional_agent).to receive(:instance_of?).with(::Agent).and_return(true)
      expect(subject.payload(occasional_agent)[:user][:user_access_type].to_s).to eq('IT_OCCASIONAL_AGENT')
    end

    it 'returns the access type for full time agent' do
      allow(agent).to receive(:instance_of?).with(::Agent).and_return(true)
      expect(subject.payload(agent)[:user][:user_access_type].to_s).to eq('FULL_TIME_AGENT')
    end
  end

  describe '.sync?' do
    it 'returns false if freshid_uuid is nil' do
      allow(requester).to receive(:freshid_uuid).and_return(nil)
      expect(subject.sync?(requester)).to be_falsey
    end

    it 'returns false if user is a helpdesk agent' do
      allow(requester).to receive(:helpdesk_agent).and_return(true)
      expect(subject.sync?(requester)).to be_falsey
    end

    it 'returns true if action is create' do
      expect(subject.sync?(requester, :create)).to be_truthy
    end

    it 'returns true if there are changes in CHANGE_SET_LIST' do
      allow(requester).to receive(:previous_changes).and_return({ 'user_role' => [nil, 'admin'] })
      expect(subject.sync?(requester)).to be_truthy
    end

    it 'returns false if there are no changes in CHANGE_SET_LIST' do
      allow(requester).to receive(:previous_changes).and_return({})
      expect(subject.sync?(requester)).to be_falsey
    end
  end

  describe '.restore?' do
    it 'returns true if user was deleted and is now restored' do
      allow(requester).to receive(:previous_changes).and_return({ 'deleted' => [true, false] })
      allow(requester).to receive(:deleted).and_return(false)
      expect(subject.restore?(requester)).to be_truthy
    end

    it 'returns false if user was not restored' do
      allow(requester).to receive(:previous_changes).and_return({})
      expect(subject.restore?(requester)).to be_falsey
    end
  end

  describe '#update' do
    it 'raises an error if update response is nil' do
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:update).and_return(nil)
      expect { subject.update({}) }.to raise_error(Freshid::V2::Extensions::FreshidExtensionError, 'Freshid user update failed')
    end

    it 'does not raise an error if update response is not nil' do
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:update).and_return(true)
      expect { subject.update({}) }.not_to raise_error
    end
  end

  describe '#enqueue_freshid_update' do
    let(:system_user) { instance_double(Freshid::V2::Extensions::User::SystemUser, enqueue_freshid_update: true) }
    let(:transaction_action) { :update }
    let(:system_user_payload_result) { { meta: { user: { id: 123 } }, data: { name: 'Test User' } } }

    before do
      allow(Freshid::V2::Extensions::User::SystemUser).to receive(:new).and_return(system_user)
      allow(system_user).to receive(:sync?).with(requester, transaction_action).and_return(true)
      allow(::Freshid::V2::Extensions::User::SystemUser).to receive(:enqueue_freshid_update)
      allow(subject).to receive(:system_user_payload).with(system_user, requester).and_return(system_user_payload_result)
      allow(subject).to receive(:update)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Rails.logger).to receive(:info)

    end

    it 'enqueues the system user update job when sync? returns true' do
      subject.enqueue_freshid_update(requester, false, transaction_action)
      expect(Rails.logger).to have_received(:info).with("System_User #{requester.id} - freshid extensions sync enqueued")
    end
  end
end
