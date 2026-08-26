# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalPayloadHelper
  include Itil::ChangeHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  context 'when approval is in completed state' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_helpdesk_ticket(approval_status: 1)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response, approval: current_approval }))
    end
  end

  context 'when approval is in cancelled state' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_helpdesk_ticket(approval_status: 3)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id), approval_status: 3)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_already_cancelled_response, approval: current_approval }))
    end
  end

  context 'when approval is in cancelled state for itil change ticket' do
    it 'calls invalid approval and returns approval_completed template response' do
      current_approval = create_approval_for_itil_change
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response, approval: current_approval }))
    end
  end

  context 'when approval is in cancelled state and it is called from home tab' do
    it 'returns approval_completed response and does not update the underlying card' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      current_approval = create_approval_for_itil_change
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, is_home_tab: true), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response_home_tab, approval: current_approval }))
    end

    it 'returns approval_completed response and does not update the underlying card for requester' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      requester = add_new_user(@account).make_current
      current_approval = create_approval_for_itil_change(delegatee: requester)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: current_approval.id, is_home_tab: true), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response_home_tab, approval: current_approval }))
    end
  end

  describe 'Approvals microservice cases' do

    def rpc_name
      :FilterSingleApproval
    end

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before_all do
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      Thread.current[:http_user_agent] = 'test user agent'
    end

    it 'returns approval_completed response and does not update the underlying card' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], user_id: @agent.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      invalid_approval = ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval.new(params: open_approval_form_payload(approval_id: approval.id, is_home_tab: true), approval_status: 2)
      update_approval_detail_card_params = invalid_approval.send(:template_params)
      expect(update_approval_detail_card_params.dig(:meta, :approval_completed)).to be true
      expect(invalid_approval.call).to eq(expected_payload(params: { response_type: :approval_completed_response_home_tab, approval: approval }))
    end

  end
end
