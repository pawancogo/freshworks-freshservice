# frozen_string_literal: true

require 'spec_helper'
require 'helpers/payloads/construct_payload_helper'

RSpec.describe Karafka::Approval::ApprovalSetCreateAndUpdateService, type: :model do
  include ::Payloads::ConstructPayloadHelper
  include ::TicketHelper

  before_all do
    @account = create_test_account
    @agent = add_test_agent(@account)
  end

  before do
    @account.make_current
  end

  let(:action_epoch) { Time.now.to_f }
  let(:payload) { approval_set_updated['data']['payload'] }
  let(:model) { payload['model_properties'] }
  let(:model_changes) { payload.dig('changes', 'model_changes') }
  let(:associations) { payload['associations'] }
  let(:event) { 'approval_set_update' }

  let(:approval_double) { double('ApprovalRecord', member_id: 99) }

  let(:service) do
    described_class.new(
      event: event,
      model: model,
      model_changes: model_changes,
      associations: associations,
      action_epoch: action_epoch
    )
  end

  before do
    allow(::Approval::Set::Base).to receive(:call).and_return(double('ApprovalSet', status: 0))
    allow(::Approval::Chain::Base).to receive(:call).and_return(double('ApprovalChain', status: 1))
    allow(::Approval::Record::Base).to receive(:call).and_return(approval_double)
    allow(service).to receive(:fetch_approvable).and_return(nil)
    allow(service).to receive(:parallel_approvals_enabled?).and_return(true)
    service.call
  end

  describe '#update_approvable_status' do
    context 'when fetch_approvable returns nil' do
      before do
        allow(service).to receive(:fetch_approvable).and_return(nil)
      end

      it 'returns early and does not instantiate Workflow::Approval::ResumptionHandler' do
        expect(::Workflow::Approval::ResumptionHandler).not_to receive(:new)
        allow(Account).to receive(:current).and_return(@account)
        expect(@account).not_to receive(:parallel_approvals?)

        service.update_approvable_status
      end
    end

    context 'when fetch_approvable returns a PIR (Helpdesk::PostIncidentReport)' do
      let(:pir) do
        Current::MajorIncident.mim_event!
        ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
      end

      before do
        allow(service).to receive(:fetch_approvable).and_return(pir)
      end

      it 'skips PIR: does not sync status or run workflow resumption' do
        expect(pir).not_to receive(:set_approval_status)
        expect(::Workflow::Approval::ResumptionHandler).not_to receive(:new)
        allow(Account).to receive(:current).and_return(@account)
        expect(@account).not_to receive(:parallel_approvals?)
        expect(Rails.logger).to receive(:info).with('KARAFKA ApprovalSetCreateAndUpdateService - SKIPPING PIR: PIR approvals are handled by Channel API only')

        service.update_approvable_status
      end
    end

    context 'when fetch_approvable returns a non-PIR approvable (e.g. ticket)' do
      let(:approvable) { instance_double(Helpdesk::Ticket, approval_status: 1) }

      before do
        allow(service).to receive(:fetch_approvable).and_return(approvable)
      end

      it 'calls sync_approval_status_to_approvable (set_approval_status when status changed and should_update)' do
        allow(service).to receive(:parallel_approvals_enabled?).and_return(false)
        allow(service).to receive(:excluded_from_upsert?).and_return(false)
        # approval_set.status is 0 (stubbed), approvable.approval_status is 1 → status_changed; should_update true
        expect(approvable).to receive(:set_approval_status).with(0, service.approval)

        service.update_approvable_status
      end

      it 'calls process_workflow_resumption_if_applicable when can_process_wf_resumption? is true' do
        allow(service).to receive(:parallel_approvals_enabled?).and_return(true)
        allow(service).to receive(:excluded_from_upsert?).and_return(false)
        allow(approvable).to receive(:set_approval_status)
        allow(service).to receive(:can_process_wf_resumption?).and_return(true)
        allow(Rails.logger).to receive(:info)

        handler = instance_double(::Workflow::Approval::ResumptionHandler, process_resumption_event: nil)
        expect(::Workflow::Approval::ResumptionHandler).to receive(:new).with(
          approvable,
          associations['approval_chain'],
          approval_double.member_id
        ).and_return(handler)
        expect(handler).to receive(:process_resumption_event)

        service.update_approvable_status
      end

      it 'does not instantiate ResumptionHandler when can_process_wf_resumption? is false' do
        allow(service).to receive(:parallel_approvals_enabled?).and_return(true)
        allow(service).to receive(:excluded_from_upsert?).and_return(false)
        allow(approvable).to receive(:set_approval_status)
        allow(service).to receive(:can_process_wf_resumption?).and_return(false)

        expect(::Workflow::Approval::ResumptionHandler).not_to receive(:new)

        service.update_approvable_status
      end
    end
  end
end
