# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval do
  include ApprovalPayloadHelper
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  context 'when approval action is approve' do
    it 'calls approve form' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen).to receive(:call).and_return('success')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval.new(params: open_approval_form_payload(action_id: 'FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM')).call).to eq('success')
    end
  end

  context 'when approval action is reject' do
    it 'calls reject form' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen).to receive(:call).and_return('success')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval.new(params: open_approval_form_payload(action_id: 'FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM')).call).to eq('success')
    end
  end
end
