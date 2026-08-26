# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval do
  include ApprovalPayloadHelper
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  context 'when approval is not available' do
    it 'returns errors card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      expect(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket.id)).call).to eq(expected_payload(params: { response_type: :approval_not_found_response }))
    end

    it 'returns errors card and does not update the underlying card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      expect(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket.id, is_home_tab: true)).call).to eq(expected_payload(params: { response_type: :approval_not_found_response_home_tab }))
    end
  end

  context 'when approval belongs to archived ticket' do
    it 'returns errors card' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      archival_ticket = create_ticket(ticket_type: 'Service Request', status: 5)
      approval = create_service_request_approval(approvable: archival_ticket, member_id: add_new_user(@account).id)
      Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      expect(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval.new(params: open_approval_form_payload(approval_id: approval.id), archived_approval: true).call).to eq(expected_payload(params: { response_type: :archived_approval_response }))
    end
  end
end
