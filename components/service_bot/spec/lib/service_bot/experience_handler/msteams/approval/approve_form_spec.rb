# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalActionsHelper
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
      ticket = create_ticket(ticket_type: 'Service Request')
      current_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, delegatee_id: @agent.id)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    it 'returns approve form when delegatee_id is not current user' do
      user_id = add_new_user(@account).id
      ticket = create_ticket(ticket_type: 'Service Request')
      current_approval = create_service_request_approval(approvable: ticket, member_id: user_id, delegatee_id: user_id)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm).to receive(:approval).and_return(current_approval)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    context 'when locale is set to german' do
      it 'returns approve form in german locale' do
        I18n.locale = 'de'
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, delegatee_id: @agent.id)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
          .to eq(expected_payload(params: { response_type: :open_approve_form_in_german, approval: current_approval }))
      ensure
        I18n.locale = I18n.default_locale
      end
    end
  end

  describe 'Approvals microservice cases' do

    before_all do
      @ticket = create_ticket({ requester_id: @agent.id, status: 5 })
    end

    it 'should returns approve form when flag disabled case' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      current_approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id, delegatee_id: @agent.id)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: current_approval }))
    end

    it 'should returns approve form' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: @agent.id, delegatee_id: @agent.id }))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm).to receive(:approval).and_return(approval)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: approval }))
    end

    it 'returns approve form when delegatee_id is not current user' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      user_id = add_new_user(@account).id
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: user_id, delegatee_id: user_id }))
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm).to receive(:approval).and_return(approval)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm.new(params: open_approval_form_payload(approval_id: approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_approve_form_response, approval: approval }))
    end
  end
end
