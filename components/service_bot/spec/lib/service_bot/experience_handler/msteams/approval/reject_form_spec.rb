# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm do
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

  describe '#open_reject_form' do
    context 'when there is no error in approval action' do
      it 'returns reject form' do
        current_approval = create_approval_for_helpdesk_ticket
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
          .to eq(expected_payload(params: { response_type: :open_reject_form_response, approval: current_approval }))
      end
    end

    context 'when there is error in approval action' do
      it 'returns reject form with error message' do
        current_approval = create_approval_for_helpdesk_ticket
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: open_approval_form_payload(approval_id: current_approval.id), errors: true).call)
          .to eq(expected_payload(params: { response_type: :open_reject_form_response_with_error, approval: current_approval }))
      end
    end

    context 'when locale is set to german' do
      it 'returns reject form in german locale' do
        I18n.locale = 'de'
        current_approval = create_approval_for_helpdesk_ticket
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: open_approval_form_payload(approval_id: current_approval.id)).call)
          .to eq(expected_payload(params: { response_type: :open_reject_form_in_german, approval: current_approval }))
      ensure
        I18n.locale = I18n.default_locale
      end
    end
  end

  describe 'Approvals microservice cases' do

    before_all do
      @ticket = create_ticket({ requester_id: @agent.id, status: 5 })
    end

    it 'returns reject form when there is no error in approval action' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: @agent.id, delegatee_id: @agent.id }))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm).to receive(:approval).and_return(approval)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: open_approval_form_payload(approval_id: approval.id)).call)
        .to eq(expected_payload(params: { response_type: :open_reject_form_response, approval: approval }))
    end

    it 'returns reject form with error message when there is error in approval action' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, member_id: @agent.id, delegatee_id: @agent.id }))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm).to receive(:approval).and_return(approval)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return(approval.approval_token)
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: open_approval_form_payload(approval_id: approval.id), errors: true).call)
        .to eq(expected_payload(params: { response_type: :open_reject_form_response_with_error, approval: approval }))
    end
  end
end
