# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalActionsHelper
  include Itil::ChangeHelper

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  context 'when approval is in approved state' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_helpdesk_ticket(approval_status: 1)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:notify_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(update_approval_detail_card_params.dig(:meta, :status)).to eq('rejected')
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response, approval: current_approval }, width: 'small'))
      invalid_approval.call
    end
  end

  context 'when approval is in cancelled state' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_helpdesk_ticket(approval_status: 3)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 3)
      update_approval_detail_card_params = invalid_approval.send(:notify_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(update_approval_detail_card_params.dig(:meta, :status)).to eq('cancelled')
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_already_cancelled_response, approval: current_approval }, width: 'small'))
      invalid_approval.call
    end
  end

  context 'when approval is in cancelled state for itil change' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_itil_change
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 3)
      update_approval_detail_card_params = invalid_approval.send(:notify_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(update_approval_detail_card_params.dig(:meta, :status)).to eq('cancelled')
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_already_cancelled_response, approval: current_approval }, width: 'small'))
      invalid_approval.call
    end
  end

  context 'when approval is in cancelled state for itil change and requester' do
    it 'calls invalid approval and returns approval_completed template response' do
      requester = add_new_user(@account).make_current
      current_approval = create_approval_for_itil_change(delegatee: requester)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 3)
      update_approval_detail_card_params = invalid_approval.send(:notify_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(update_approval_detail_card_params.dig(:meta, :status)).to eq('cancelled')
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_already_cancelled_response, approval: current_approval }, width: 'small'))
      invalid_approval.call
    end
  end

  context 'when approval helpdesk ticket and user is agent' do
    it 'it should return approval button for helpdesk agent' do
      @agent.make_current
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      current_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, status: 1)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 2)
      buttons = invalid_approval.send(:buttons_list)
      expect(buttons).to eq(%w[conversation_reply approval_approval_status])
    end
  end

  context 'when approval helpdesk ticket and user is requester' do
    it 'it should return approval button for requester' do
      requester = add_new_user(@account).make_current
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      current_approval = create_service_request_approval(approvable: ticket, member_id: requester.id, status: 1)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 2)
      buttons = invalid_approval.send(:buttons_list)
      expect(buttons).to eq(%w(approval_approval_status))
    end
  end

  context 'when approval helpdesk ticket and context_enhancement_in_ticket_view is enabled and ticket is already approved' do
    it 'returns approval card with context enhancement details' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view?).and_return(true)
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      current_approval = create_service_request_approval(approvable: ticket, member_id: User.current.id, status: 2)
      invalid_approval = ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, approval_action: 'approval_approve'), approval_status: 2)
      expect(invalid_approval.send(:template)).to eq(:approval_detail_context_enhancement)
    end
  end
end
