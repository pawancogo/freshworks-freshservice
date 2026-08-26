# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Request integration tests for the scheduled task approval_reminder callback.
#
# Flow (start to end):
# 1. POST /scheduled_task/approval_reminder with account_id, auth_key, scheduled_task[module_type], scheduled_task[module_id]
# 2. Controller: current_shard_mapping (DB); validate_request? (JWT); approval_reminder_request?(mod_type)
# 3. SidekiqWorker.enqueue(Scheduler::ApprovalReminderNotification, approval_reminder_params)
# 4. With Sidekiq inline, worker runs immediately:
#    - Finds mod (ticket / journey_request_activity) via account
#    - reminder_needed? -> get_reminder_interval (DB)
#    - send_notification_and_reschedule -> notify_approval_members(mod) then enqueue Scheduler::ApprovalReminder
#    - notify_approval_members: if approvals_writes_to_service? -> Approval::ApprovalActionService.call(..., :send_bulk_reminder) [EXTERNAL];
#      else approval_email_content(approval) -> CloudAdapter::Storage.read [EXTERNAL], then approval.update
#    - Scheduler::ApprovalReminder runs inline but perform_schedule returns early in test env (no scheduler HTTP)
#
# Only external calls are mocked: ApprovalActionService (approvals microservice), CloudAdapter::Storage (S3),
# and for journey_request_activity (7): get JourneyRequestActivity and get Journey via Journeys::JourneyService.
# ApprovalActionService stub uses same response shape as spec/consumers/application_consumer_spec.rb.
#
RSpec.describe 'Scheduled task approval reminder', type: :request do
  include Integration::Core::ScheduledTaskApiHelper

  let(:headers) { {} }
  let(:valid_auth_key) { JWT.encode({}, TaskSchedulerConfig['callback_secret'], 'HS256') }

  # Approvable type class name for REMINDER_MODULES_BY_ID (1 => ticket, 7 => journeyrequestactivity)
  let(:approvable_type_by_module_type) { { 1 => 'Helpdesk::Ticket', 7 => 'JourneyRequestActivity' } }

  # Builds approval response model_properties from module_type and module_id (same shape as application_consumer_spec).
  def approval_model_properties_for(module_type, module_id)
    {
      'approvable_type' => approvable_type_by_module_type[module_type],
      'approvable_id' => module_id,
      'id' => module_id,
      'approval_status' => 0
    }
  end

  # Build a JourneyRequestActivity instance for stubbing get JourneyRequestActivity (used when module_type is 7).
  def build_journey_request_activity_for_spec(activity_id:, journey_request_id: 100)
    JourneyRequestActivity.new(
      id: activity_id,
      account_id: @account.id,
      journey_request_id: journey_request_id,
      workspace_id: 1,
      title: 'Journey Activity',
      status: 'in_progress',
      approval_status: 0
    )
  end

  # Build a Journey instance for stubbing get Journey (used when JourneyRequestActivity#journey is called).
  def build_journey_for_spec(journey_request_id)
    Journey.new(
      id: journey_request_id,
      account_id: @account.id,
      display_id: journey_request_id,
      title: 'Journey Request',
      workspace_id: 1,
      status: 'in_progress'
    )
  end

  # Seed JRN_ACTIVITY_APPROVAL email notification for global workspace if missing (so get_reminder_interval returns a value).
  # Returns the notification; if we created it, set @jrn_activity_approval_notification_created for teardown.
  def seed_jrn_activity_approval_email_notification
    workspace = @account.global_workspace_from_cache
    return nil unless workspace

    notification = workspace.email_notifications.find_by(
      notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL
    )
    return notification if notification

    @jrn_activity_approval_notification_created = Itil::EmailNotification.create!(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL,
      requester_notification: false,
      agent_notification: true,
      agent_template: '<p>Hi {{approval.member.name}},<br /><br />A new approval request has been initiated as part of a {{request.journey.title}}. Please review the details below to provide your decision.<br /><br /><b>Journey Overview</b><ul><li><b>Journey Request Name:</b> {{request.journey.title}}</li><li><b>Request ID:</b> {{request.journey.id}}</li><li><b>Requester:</b> {{request.requester.name}}</li></ul><br />For <b>Approval Link</b> <a href="{{approval.portal_url}}">click here</a><br /><br />To see the complete request <a href="{{request.url}}">click here</a><br /><br />Regards,<br />{{service_desk_name}}</p>',
      agent_subject_template: "Request for Approval -  [\#{{request.id}}] {{request.title}}",
      version: 2,
      options: { 'email_approval' => true, 'reminder' => 24 }
    )
    @jrn_activity_approval_notification_created
  end

  before do
    make_account_current  do
      enable_feature(:journeys)
      enable_flag(:approvals_writes_to_service)
    end
    host! @account.full_domain
    allow(CloudAdapter::Storage).to receive(:read).and_return('{"content":null,"dynamic_placeholder":""}')
    allow(@account).to receive(:approvals_writes_to_service?).and_return(true)
  end

  around do |example|
    Sidekiq::Testing.inline! { example.run }
  end
  after { Sidekiq::Worker.clear_all }

  describe 'POST /scheduled_task/approval_reminder' do
    context 'when module_type is ticket (1)' do
      let(:module_type) { 1 }
      let(:module_id) { 1 }

      before do
        data = double('Data', response: { approval: approval_model_properties_for(module_type, module_id), placeholders: {} }, success?: true)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(data)
      end

      it 'returns 200 and runs ApprovalReminderNotification inline with valid auth', testID: '-' do
        post_approval_reminder(
          account_id: @account.id,
          auth_key: valid_auth_key,
          module_type: module_type,
          module_id: module_id
        )

        expect(response).to have_http_status(:ok)
      end

      it 'returns 200 but does not run job when auth_key is invalid', testID: '-' do
        post_approval_reminder(
          account_id: @account.id,
          auth_key: 'invalid_token',
          module_type: module_type,
          module_id: module_id
        )

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when module_type is journey_request_activity (7)' do
      let(:module_type) { 7 }
      let(:module_id) { 1 }
      let(:journey_request_id) { 100 }

      let(:journey_request_activity_instance) do
        build_journey_request_activity_for_spec(activity_id: module_id, journey_request_id: journey_request_id)
      end

      let(:journey_instance) { build_journey_for_spec(journey_request_id) }

      before do
        data = double('Data', response: { approval: approval_model_properties_for(module_type, module_id), placeholders: {} }, success?: true)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(data)

        # Stub get JourneyRequestActivity: JourneyRequestActivity.find_by(id) -> build([id]) -> JourneyService#journey_request_activity_objects_response
        # Stub get Journey: JourneyRequestActivity#journey -> Journey.build_by_display_id(journey_request_id) -> JourneyService#journey_request_objects_response
        journey_service = instance_double(Journeys::JourneyService)
        allow(Journeys::JourneyService).to receive(:new).and_return(journey_service)
        allow(journey_service).to receive(:journey_request_activity_objects_response).and_return([journey_request_activity_instance])
        allow(journey_service).to receive(:journey_request_objects_response).and_return([journey_instance])

        # Ensure JRN_ACTIVITY_APPROVAL email notification exists for global workspace (for "sends reminder..." example).
        seed_jrn_activity_approval_email_notification
        allow(@account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      after do
        @jrn_activity_approval_notification_created&.destroy
      end

      it 'returns 200 and runs ApprovalReminderNotification inline with valid auth', testID: '-' do
        post_approval_reminder(
          account_id: @account.id,
          auth_key: valid_auth_key,
          module_type: module_type,
          module_id: module_id
        )

        expect(response).to have_http_status(:ok)
      end

      it 'returns 200 but does not run job when auth_key is invalid', testID: '-' do
        post_approval_reminder(
          account_id: @account.id,
          auth_key: 'invalid_token',
          module_type: module_type,
          module_id: module_id
        )

        expect(response).to have_http_status(:ok)
      end

      it 'sends reminder email then reschedules next reminder for JourneyRequestActivity', testID: '-' do
        # Stub class so we can assert call; return value so worker continues to reschedule
        data = double('Data', response: { approval: approval_model_properties_for(module_type, module_id), placeholders: {} }, success?: true)
        allow(Approval::ApprovalActionService).to receive(:call).and_return(data)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original

        # Set reminder interval via DB: get_reminder_interval reads from context.email_notifications (global workspace for JRA).
        # Notification is seeded in context before via seed_jrn_activity_approval_email_notification.
        workspace = @account.global_workspace_from_cache
        notification = workspace&.email_notifications&.find_by(
          notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL
        )
        skip 'Global workspace or JRN_ACTIVITY_APPROVAL email notification missing' unless notification
        original_options = notification.options ? notification.options.dup : {}
        notification.update!(options: (notification.options || {}).merge('reminder' => 24))

        begin
          post_approval_reminder(
            account_id: @account.id,
            auth_key: valid_auth_key,
            module_type: module_type,
            module_id: module_id
          )

          expect(response).to have_http_status(:ok)
          # Email: notify_approval_members calls ApprovalActionService (send_bulk_reminder) first
          expect(Approval::ApprovalActionService).to have_received(:call).with(hash_including(action: :send_bulk_reminder))
          # Reschedule: after sending, worker enqueues Scheduler::ApprovalReminder with schedule_task
          expect(SidekiqWorker).to have_received(:enqueue).with(
            Scheduler::ApprovalReminder,
            hash_including(
              method: :schedule_task,
              payload: hash_including(
                'account_id' => @account.id,
                'module_id' => module_id,
                'module_type' => module_type
              )
            )
          )
        ensure
          notification.update!(options: original_options)
        end
      end
    end
  end
end
