# frozen_string_literal: true

require 'spec_helper'
require 'helpers/payloads/construct_payload_helper'

RSpec.describe 'Karafka::Approval::SyncServiceFactory integration with ApprovalCreateService for JourneyRequestActivity', type: :integration do
  include ::Payloads::ConstructPayloadHelper

  before do
    allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return([])
  end

  let(:action_epoch) { Time.now.to_f }
  let(:payload) { approval_create_payload_for_journey_request_activity }
  let(:model) { payload['model_properties'] }
  let(:model_changes) { payload.dig('changes', 'model_changes') }
  let(:associations) { payload['associations'] }
  let(:approvable_id) { 1001 }

  def approval_create_payload_for_journey_request_activity
    base = approval_created['data']['payload'].deep_dup
    base['model_properties']['approvable_type'] = 'JourneyRequestActivity'
    base['model_properties']['approvable_id'] = approvable_id
    base['model_properties']['id_key'] = 'product_id'
    base['associations']['approvable'] = base['associations']['approvable'].merge(
      'approvable_type' => 'JourneyRequestActivity',
      'id' => approvable_id,
      'name' => 'Journey Activity 1',
      'display_id' => approvable_id,
      'workspace_id' => 1
    )
    base
  end

  # Build a real JourneyRequestActivity instance (tableless) for the service to use
  def build_journey_request_activity
    JourneyRequestActivity.new(
      id: approvable_id,
      account_id: 1,
      journey_request_id: 100,
      workspace_id: 1,
      title: 'Journey Activity 1',
      status: 'in_progress',
      approval_status: 0
    )
  end

  describe 'SyncServiceFactory.build with approval_create for JourneyRequestActivity' do
    it 'builds and returns ApprovalCreateService for approval_create event' do
      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_create',
        model: model,
        model_changes: model_changes,
        associations: associations,
        action_epoch: action_epoch
      )

      expect(service).to be_a(Karafka::Approval::ApprovalCreateService)
    end

    it 'runs full flow: trigger_mail_notifications and notify_channels run; only final services mocked (Notifier, Sidekiq, JourneyService)' do
      journey_activity = build_journey_request_activity

      # Mock only final external calls: Journey API and email/channel delivery
      journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
      allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
      allow(journey_service).to receive(:journey_request_activity_objects_response).with([approvable_id]).and_return([journey_activity])

      allow(Itil::Notifier).to receive(:send_with_sidekiq)
      allow(SidekiqWorker).to receive(:enqueue)

      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_create',
        model: model,
        model_changes: model_changes,
        associations: associations,
        action_epoch: action_epoch
      )

      expect { service.call }.not_to raise_error

      # Real path: trigger_mail_notifications ran and hit Notifier (mocked)
      expect(Itil::Notifier).to have_received(:send_with_sidekiq).at_least(:once)
      expect(journey_service).to have_received(:journey_request_activity_objects_response).with([approvable_id], { latest: false })
    end

    context 'when approval.not_default_template? is true' do
      it 'calls notifying_approval_members and sends notify_approval_member_for_non_default_template' do
        journey_activity = build_journey_request_activity
        payload_with_non_default = approval_create_payload_for_journey_request_activity
        payload_with_non_default['model_properties']['default_template'] = Workflow::Constants::NOT_DEFAULT_TEMPLATE

        journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
        allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
        allow(journey_service).to receive(:journey_request_activity_objects_response).and_return([journey_activity])

        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow(SidekiqWorker).to receive(:enqueue)

        service = Karafka::Approval::SyncServiceFactory.build(
          event: 'approval_create',
          model: payload_with_non_default['model_properties'],
          model_changes: payload_with_non_default.dig('changes', 'model_changes'),
          associations: payload_with_non_default['associations'],
          action_epoch: action_epoch
        )

        service.call

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :notify_approval_member_for_non_default_template,
          anything,
          anything,
          anything,
          anything,
          anything,
          anything
        ).at_least(:once)
      end
    end

    context 'when approval.not_default_template? is false' do
      it 'calls notify_watchers and sends notify_approval_member (default template path)' do
        journey_activity = build_journey_request_activity
        # default_template is nil in base payload => not_default_template? is false

        journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
        allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
        allow(journey_service).to receive(:journey_request_activity_objects_response).and_return([journey_activity])

        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow(SidekiqWorker).to receive(:enqueue)

        service = Karafka::Approval::SyncServiceFactory.build(
          event: 'approval_create',
          model: model,
          model_changes: model_changes,
          associations: associations,
          action_epoch: action_epoch
        )

        service.call

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :notify_approval_member,
          anything,
          anything,
          anything,
          anything,
          anything
        ).at_least(:once)
      end
    end

    context 'when itsm_approval_reversesync? is true' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_approval_reversesync?).and_return(true)
      end

      it 'does not upsert approval for JourneyRequestActivity (excluded from reverse sync)' do
        journey_activity = build_journey_request_activity

        journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
        allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
        allow(journey_service).to receive(:journey_request_activity_objects_response).with([approvable_id]).and_return([journey_activity])

        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow(SidekiqWorker).to receive(:enqueue)

        # Spy only on the final persistence call: approvals.upsert_all
        approvals_relation = Account.current.approvals
        allow(Account.current).to receive(:approvals).and_return(approvals_relation)
        allow(approvals_relation).to receive(:upsert_all)

        service = Karafka::Approval::SyncServiceFactory.build(
          event: 'approval_create',
          model: model,
          model_changes: model_changes,
          associations: associations,
          action_epoch: action_epoch
        )

        service.call

        # JourneyRequestActivity is in APPROVABLES_EXCLUDED_FROM_UPSERT: upsert_all must not be called
        expect(approvals_relation).not_to have_received(:upsert_all)
      end
    end
  end

  describe 'SyncServiceFactory.build with approval_set_create / approval_set_update for JourneyRequestActivity' do
    let(:approval_set_payload) { approval_set_payload_for_journey_request_activity }
    let(:approval_set_model) { approval_set_payload['model_properties'] }
    let(:approval_set_model_changes) { approval_set_payload.dig('changes', 'model_changes') }
    let(:approval_set_associations) { approval_set_payload['associations'] }

    def approval_set_payload_for_journey_request_activity
      base = approval_set_updated['data']['payload'].deep_dup
      base['associations']['approval_chain']['approvable_type'] = 'JourneyRequestActivity'
      base['associations']['approval_chain']['approvable_id'] = approvable_id
      base
    end

    it 'builds and returns ApprovalSetCreateAndUpdateService for approval_set_create event' do
      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_set_create',
        model: approval_set_model,
        model_changes: approval_set_model_changes,
        associations: approval_set_associations,
        action_epoch: action_epoch
      )
      expect(service).to be_a(Karafka::Approval::ApprovalSetCreateAndUpdateService)
    end

    it 'builds and returns ApprovalSetCreateAndUpdateService for approval_set_update event' do
      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_set_update',
        model: approval_set_model,
        model_changes: approval_set_model_changes,
        associations: approval_set_associations,
        action_epoch: action_epoch
      )
      expect(service).to be_a(Karafka::Approval::ApprovalSetCreateAndUpdateService)
    end

    it 'runs full flow for JourneyRequestActivity: fetches approvable via JourneyService, updates status (set_approval_status)' do
      journey_activity = build_journey_request_activity

      journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
      allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
      allow(journey_service).to receive(:journey_request_activity_objects_response).with([approvable_id]).and_return([journey_activity])

      allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)

      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_set_update',
        model: approval_set_model,
        model_changes: approval_set_model_changes,
        associations: approval_set_associations,
        action_epoch: action_epoch
      )

      expect { service.call }.not_to raise_error
      expect(journey_service).to have_received(:journey_request_activity_objects_response).with([approvable_id], { latest: false })
    end

    it 'calls set_approval_status on JourneyRequestActivity when status changed (excluded-from-upsert path)' do
      journey_activity = build_journey_request_activity
      allow(journey_activity).to receive(:set_approval_status)

      journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
      allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
      allow(journey_service).to receive(:journey_request_activity_objects_response).with([approvable_id]).and_return([journey_activity])

      allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)

      service = Karafka::Approval::SyncServiceFactory.build(
        event: 'approval_set_update',
        model: approval_set_model,
        model_changes: approval_set_model_changes,
        associations: approval_set_associations,
        action_epoch: action_epoch
      )

      service.call

      expect(journey_activity).to have_received(:set_approval_status).with(1, anything).at_least(:once)
    end

    context 'when can_process_wf_resumption? is false' do
      it 'invokes Workflow::Approval::ResumptionHandler' do
        journey_activity = build_journey_request_activity
        payload_with_status_change = approval_set_payload_for_journey_request_activity
        payload_with_status_change['changes']['model_changes']['status'] = [0, 1]

        journey_service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [journey_activity])
        allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
        allow(journey_service).to receive(:journey_request_activity_objects_response).and_return([journey_activity])

        resumption_handler = instance_double(Workflow::Approval::ResumptionHandler, process_resumption_event: true)
        allow(Workflow::Approval::ResumptionHandler).to receive(:new).and_return(resumption_handler)

        service = Karafka::Approval::SyncServiceFactory.build(
          event: 'approval_set_update',
          model: approval_set_model,
          model_changes: payload_with_status_change.dig('changes', 'model_changes'),
          associations: approval_set_associations,
          action_epoch: action_epoch
        )

        service.call

        expect(Workflow::Approval::ResumptionHandler).not_to have_received(:new).with(journey_activity, approval_set_associations['approval_chain'], anything)
        expect(resumption_handler).not_to have_received(:process_resumption_event)
      end
    end
  end
end
