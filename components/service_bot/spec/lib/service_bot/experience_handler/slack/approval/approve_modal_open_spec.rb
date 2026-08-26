# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalPayloadHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  describe '#open_approve_form' do
    it 'returns approve form' do
      current_approval = create_approval_for_helpdesk_ticket
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    it 'returns approve form' do
      user_id = add_new_user(@account).id
      ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      current_approval = create_service_request_approval(approvable: ticket, member_id: user_id, delegatee_id: user_id)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen).to receive(:approval).and_return(current_approval)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    it 'returns approve form and sets is_home_tab to true' do
      user_id = add_new_user(@account).id
      ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      current_approval = create_service_request_approval(approvable: ticket, member_id: user_id, delegatee_id: user_id)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen).to receive(:approval).and_return(current_approval)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: current_approval.id, is_home_tab: true)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval, is_home_tab: true }))
    end
  end

  describe 'Approvals microservice cases' do

    before_all do
      @user = add_new_user(@account)
      @ticket = create_ticket({ requester_id: @user.id, status: 5 }, create_group(@account, { name: 'Support' }))
    end

    it 'should returns approve form when flag disabled case' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      current_approval = create_approval_for_helpdesk_ticket
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    it 'should returns approve form' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: @user.id, delegatee_id: @user.id }))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen).to receive(:approval).and_return(approval)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: approval }))
    end

    it 'returns approve form and sets is_home_tab to true' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: @user.id, delegatee_id: @user.id }))
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen).to receive(:approval).and_return(approval)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen.new(params: open_approval_form_payload(approval_id: approval.id, is_home_tab: true)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: approval, is_home_tab: true }))
    end
  end
end
