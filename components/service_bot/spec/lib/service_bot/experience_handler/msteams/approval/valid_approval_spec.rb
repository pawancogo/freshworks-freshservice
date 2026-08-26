# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval do
  include ApprovalActionsHelper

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
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm).to receive(:call).and_return('success')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval.new(params: open_approval_form_payload(approval_action: 'approval_approve')).call).to eq('success')
    end
  end

  context 'when approval action is reject' do
    it 'calls reject form' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm).to receive(:call).and_return('success')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval.new(params: open_approval_form_payload(approval_action: 'approval_reject')).call).to eq('success')
    end
  end
end
