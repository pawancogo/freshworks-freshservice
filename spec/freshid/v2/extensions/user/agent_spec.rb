# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::User::Agent do
  include_context 'extension sync setup'

  let(:context) { { user: { freshid_uuid: agent.user.freshid_uuid }, account: { organisation_domain: agent.account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      expected_meta = {
        account: {
          full_domain: agent.account.full_domain,
          organisation_domain: agent.account.organisation_domain
        },
        user: {
          freshid_uuid: agent.user.freshid_uuid
        }
      }
      expect(subject.meta(agent)).to eq(expected_meta)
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
          account_domain: agent.account.full_domain,
          user_access_type: :FULL_TIME_AGENT
        },
        user_account:{
          account_identifier: agent.account.freshid_account_id.to_s,
          product_user_id: agent.user.id.to_s,
          user_extensions: {
            helpdesk_agent: 1,
            license_type: 1,
            user_role: 0
          }
        }
      }
      expect(subject.payload(agent)).to eq(expected_payload)
    end

    it 'returns the user_access_type for occasional agent' do
      expect(subject.payload(occasional_agent)[:user][:user_access_type].to_s).to eq('IT_OCCASIONAL_AGENT')
    end
  end

  describe '.sync?' do
    it 'returns false if freshid_uuid is nil' do
      allow(agent.user).to receive(:freshid_uuid).and_return(nil)
      expect(subject.sync?(agent)).to be_falsey
    end

    it 'returns true if action is create' do
      expect(subject.sync?(agent, :create)).to be_truthy
    end

    it 'returns true if there are changes in CHANGE_SET_LIST' do
      allow(agent).to receive(:previous_changes).and_return({ 'user_role' => [nil, 'admin'] })
      expect(subject.sync?(agent)).to be_truthy
    end

    it 'returns false if there are no changes in CHANGE_SET_LIST' do
      allow(agent).to receive(:previous_changes).and_return({})
      expect(subject.sync?(agent)).to be_falsey
    end
  end

  it 'calls sync_extension_fid with :create on post create callback' do
    agent = Agent.new
    allow(agent).to receive(:trigger_sb_central_changes).and_return(nil)
    allow(agent).to receive(:sync_extension_fid).and_return(nil)
    allow(agent).to receive(:user).and_return(agent_user)
    agent.trigger_sb_post_create_callbacks
  end

  it 'calls sync_extension_fid logs an error when an exception is raised' do
    allow(BaseRedis).to receive(:get_key).and_return('enabled')
    allow(Rails.logger).to receive(:error)
    allow(Freshid::V2::Extensions::Factory).to receive_message_chain(:for, :sync_extensions).and_raise(StandardError.new('Test error'))

    Agent.new.sync_extensions_fid
    expect(Rails.logger).to have_received(:error).with(/Error syncing Freshid extensions in sync_extensions_fid: Test error/)
  end

  describe '#update' do
    before do
      allow(Users::Permissions::VersionManager).to receive(:increment_if_successful)
    end

    it 'raises an error if update response is nil' do
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:update).and_return(nil)
      expect { subject.update({}) }.to raise_error(Freshid::V2::Extensions::FreshidExtensionError, 'Freshid agent update failed')
    end

    it 'does not raise an error if update response is not nil' do
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:update).and_return(true)
      expect { subject.update({}) }.not_to raise_error
    end
  end
end
