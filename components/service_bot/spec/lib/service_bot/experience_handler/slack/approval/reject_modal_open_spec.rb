# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen do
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

  describe '#open_reject_form' do
    context 'when there is no error in approval action' do
      it 'returns reject form' do
        current_approval = create_approval_for_helpdesk_ticket
        expect(ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
          .to eq(expected_payload(params: { response_type: :open_reject_form_response, approval: current_approval }))
      end
    end

    context 'Approval microservice cases' do
      it 'returns reject form when there is no error in approval action' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        user = add_new_user(@account)
        ticket = create_ticket({ requester_id: user.id, status: 5 })
        approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, member_id: user.id, delegatee_id: user.id }))
        allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
        expect(ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen.new(params: open_approval_form_payload(approval_id: approval.id)).call)
          .to eq(expected_payload(params: { response_type: :open_reject_form_response, approval: approval }))
      end
    end
  end
end
