# frozen_string_literal: true

# End-to-end integration tests for ApprovalsConsumer.
#
# Flow: Karafka message → ApprovalsConsumer#consume → process_message → consume_message
#       → Karafka::Approval::SyncService.call → SyncServiceFactory.build(...).call
#
# - Sidekiq runs inline for all examples.
# - Only external calls are mocked:
#   - Journey channel API: Journeys::ApiHelper.perform_api_call (get_journey_request_activity_by_ids, get_journey_request_by_display_ids)
#   - Approval gRPC: Approvals::V1::Private::Client#approval_placeholder_data, #send_bulk_reminder
#   - Email delivery: ActionMailer::MessageDelivery#deliver_custom
# - Covers all EVENT_SERVICE_MAP events and approvables: ticket, change, JourneyRequestActivity.
#
require 'karafka/testing/rspec/helpers'
require 'helpers/payloads/construct_payload_helper'
require 'middleware/karafka/configuration'
require 'middleware/karafka/thread_data'
require 'middleware/karafka/logging'
require 'middleware/karafka/multitenancy'

RSpec.describe 'ApprovalsConsumer end-to-end', type: :consumer do
  include ::Karafka::Testing::RSpec::Helpers
  include ::Payloads::ConstructPayloadHelper
  include ::Ticket::TicketsTestHelper
  include Itil::ChangeHelper

  let(:event_service_map) { Karafka::Approval::SyncServiceFactory::EVENT_SERVICE_MAP }

  before_all do
    Karafka::App.routes.clear
    Karafka::App.routes.draw do
      topic 'approvals-consumer-integration-topic' do
        consumer ApprovalsConsumer
      end
    end
  end

  after(:all) do
    Karafka::App.routes.clear
  end

  let(:account) { Account.fetch_by_id(1) }

  around do |example|
    Sidekiq::Testing.inline! { example.run }
  end

  before do
    account.make_current
    allow(Account).to receive(:find_by).with(id: '1').and_return(account)
    allow(account).to receive(:make_current).and_call_original
    allow(account).to receive(:parallel_approvals?).and_return(false)
    allow(account).to receive(:approvals_writes_to_service?).and_return(true)
  end

  after do
    Sidekiq::Worker.clear_all
  end

  subject(:consumer) { karafka.consumer_for('approvals-consumer-integration-topic') }

  # Build message payload as consumed by process_message: data.payload_type, data.payload (model_properties, associations, changes, action_epoch)
  def wrap_payload(event_type, payload_hash)
    {
      'data' => {
        'account_id' => 1,
        'payload_type' => event_type,
        'payload' => payload_hash
      }
    }
  end

  # Seed JRN_ACTIVITY_APPROVAL email notification for global workspace if missing (needed for JourneyRequestActivity notification flow).
  # Sets @jrn_activity_approval_notification_created when we create it so teardown can destroy only our record.
  def seed_jrn_activity_approval_email_notification
    workspace = account.global_workspace_from_cache
    return nil unless workspace

    notification = workspace.email_notifications.find_by(
      notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL
    )
    return notification if notification

    @jrn_activity_approval_notification_created = Itil::EmailNotification.create!(
      account_id: account.id,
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

  # approval_destroy payload: only model_properties with id needed
  def approval_destroy_payload(approval_id: 1)
    wrap_payload('approval_destroy', {
                  'model_properties' => { 'id' => approval_id },
                  'associations' => {},
                  'action_epoch' => Time.now.to_f
                })
  end

  # Stub external channel API for journey data (used by JourneyRequestActivity / Journey lookups).
  # Stubs Journeys::ApiHelper.perform_api_call so get_journey_request_activity_by_ids and
  # get_journey_request_by_display_ids return without hitting the real journey service.
  # jra_approval_status: optional initial approval_status for JRA (0=requested, 4=not_requested, etc.)
  def journey_channel_stub_body(endpoint, path_params, jra_attrs, journey_attrs)
    case endpoint
    when :get_journey_request_activity_by_ids
      ids = Array(path_params[:ids]).flatten
      { 'journey_request_activities' => ids.map { |id| jra_attrs.merge('id' => id.to_i) } }
    when :get_journey_request_by_display_ids
      { 'journey_requests' => [journey_attrs] }
    end
  end

  def stub_journey_channel_api(approvable_id: 1001, jra_approval_status: 0)
    jra_attrs = {
      'id' => approvable_id,
      'account_id' => account.id,
      'journey_request_id' => 100,
      'title' => 'Journey Activity',
      'status' => 'in_progress',
      'approval_status' => jra_approval_status
    }
    journey_attrs = {
      'id' => 100,
      'account_id' => account.id,
      'display_id' => 100,
      'workspace_id' => 2,
      'title' => 'Journey',
      'status' => 'in_progress'
    }
    allow(Journeys::ApiHelper).to receive(:perform_api_call).and_wrap_original do |meth, endpoint, path_params, *rest|
      body = journey_channel_stub_body(endpoint, path_params, jra_attrs, journey_attrs)
      if body
        double(code: 200, body: body.to_json)
      else
        meth.call(endpoint, path_params, *rest)
      end
    end
  end

  # Stub external calls only: email delivery (deliver_custom) and approval gRPC (client methods).
  # Set @approval_grpc_approvable_type and @approval_grpc_approvable_id in each example so the
  # approval_placeholder_data stub returns matching data (used by notifier for template/approvable_type).
  def stub_email_delivery_and_approval_grpc
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)
    allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(true) if defined?(Mail::Message)
    # Approval microservice gRPC: placeholder data (for notification content) and send_bulk_reminder
    allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data) do
      type = instance_variable_get(:@approval_grpc_approvable_type) || 'Helpdesk::Ticket'
      id = instance_variable_get(:@approval_grpc_approvable_id) || 1
      { approval: { approvable_type: type, approvable_id: id, id: id, approval_status: 0 }, placeholders: {} }
    end
    allow_any_instance_of(Approvals::V1::Private::Client).to receive(:send_bulk_reminder).and_return(double(success?: true, response: {}))
  end

  describe 'approval_create' do
    before { stub_email_delivery_and_approval_grpc }

    context 'when approvable is Helpdesk::Ticket' do
      it 'consumes message and runs SyncService without error' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        @approval_grpc_approvable_type = 'Helpdesk::Ticket'
        @approval_grpc_approvable_id = ticket.id
        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
        payload['data']['payload']['model_properties']['approvable_id'] = ticket.id
        payload['data']['payload']['associations']['approvable']['id'] = ticket.id
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is Itil::Change' do
      it 'consumes message and runs SyncService without error' do
        change = create_change
        @approval_grpc_approvable_type = 'Itil::Change'
        @approval_grpc_approvable_id = change.id
        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'Itil::Change'
        payload['data']['payload']['model_properties']['approvable_id'] = change.id
        payload['data']['payload']['associations']['approvable']['id'] = change.id
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is JourneyRequestActivity' do
      before { seed_jrn_activity_approval_email_notification }
      after { @jrn_activity_approval_notification_created&.destroy }

      it 'consumes message and runs SyncService without error' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)

        @deliver_custom_called = false
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom) do
          @deliver_custom_called = true
          true
        end

        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
        expect(@deliver_custom_called).to be true
      end

      it 'resolves all email placeholders for JourneyRequestActivity (e.g. request.journey.title, approval.member.name)', testID: 'TC-61814450' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        # Stub gRPC to return member name for placeholder resolution
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data) do
          { approval: { approvable_type: 'JourneyRequestActivity', approvable_id: approvable_id, id: approvable_id, approval_status: 0, member: { name: 'Approval Member' } }, placeholders: {} }
        end

        delivered_bodies = []
        allow(Itil::Notifier).to receive(:email_notification).and_wrap_original do |meth, params|
          delivered_bodies << (params[:email_body] || params['email_body']) if params.is_a?(Hash) && (params[:email_body] || params['email_body'])
          meth.call(params)
        end

        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(delivered_bodies).not_to be_empty
        body = delivered_bodies.first.to_s
        # Placeholders should be resolved: journey title from channel API stub, no raw Liquid
        expect(body).to include('Journey')
        expect(body).not_to include('{{request.journey.title}}')
        expect(body).not_to include('{{approval.member.name}}')
      end

      it 'sends email to delegatee when delegatee_id is set (mock only external; assert email goes out)', testID: 'TC-61814450' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        delegatee_user = account.users.where(deleted: false).where.not(email: [nil, '']).first
        skip 'No user with email for delegatee' unless delegatee_user
        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['model_properties']['delegatee_id'] = delegatee_user.id
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        deliver_custom_count = 0
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom) do
          deliver_custom_count += 1
          true
        end
        allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(true) if defined?(Mail::Message)

        karafka.produce(payload.to_json)
        consumer.consume

        # Only external (deliver_custom) is stubbed; assert email(s) went out (member + delegatee = at least 2)
        expect(deliver_custom_count).to be >= 2
      end

      it 'sends email via notify_approval_member_for_non_default_template when default_template is NOT_DEFAULT_TEMPLATE (mock only external; assert email goes out)', testID: 'TC-61814450' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        member_user = account.users.where(deleted: false).where.not(email: [nil, '']).first
        skip 'No user with email for approval member' unless member_user
        payload = approval_created.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['model_properties']['member_id'] = member_user.id
        payload['data']['payload']['model_properties']['user_id'] = member_user.id
        payload['data']['payload']['model_properties']['default_template'] = Workflow::Constants::NOT_DEFAULT_TEMPLATE
        payload['data']['payload']['model_properties']['email_content'] = 'Approval request content for non-default template'
        payload['data']['payload']['model_properties']['email_subject'] = 'Request for Approval - non-default template'
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        @deliver_custom_called = false
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom) do
          @deliver_custom_called = true
          true
        end

        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data) do
          { approval: payload['data']['payload']['model_properties'], placeholders: {} }
        end

        karafka.produce(payload.to_json)
        consumer.consume

        # Only external (deliver_custom) is stubbed; assert email went out
        expect(@deliver_custom_called).to be true
      end
    end
  end

  describe 'approval_update' do
    before { stub_email_delivery_and_approval_grpc }

    context 'when approvable is Helpdesk::Ticket' do
      it 'consumes message and runs SyncService without error' do
        @approval_grpc_approvable_type = 'Helpdesk::Ticket'
        @approval_grpc_approvable_id = 1
        payload = approval_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is Itil::Change' do
      it 'consumes message and runs SyncService without error' do
        @approval_grpc_approvable_type = 'Itil::Change'
        @approval_grpc_approvable_id = 1
        payload = approval_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'Itil::Change'
        payload['data']['payload']['model_properties']['approvable_id'] = 1
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is JourneyRequestActivity' do
      before { seed_jrn_activity_approval_email_notification }
      after { @jrn_activity_approval_notification_created&.destroy }

      it 'triggers reminder email when reminder is true', testID: 'TC-61814450' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        @deliver_custom_called = false
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom) do
          @deliver_custom_called = true
          true
        end

        payload = approval_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['model_properties']['reminder'] = true
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(@deliver_custom_called).to be true
      end

      it 'triggers reminder email to delegatee when reminder is true and delegatee_id is set', testID: 'TC-61814450' do
        approvable_id = 1001
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        delegatee_user = account.users.where(deleted: false).where.not(email: [nil, '']).first
        skip 'No user with email for delegatee' unless delegatee_user

        send_with_sidekiq_calls = []
        allow(Itil::Notifier).to receive(:send_with_sidekiq).and_wrap_original do |meth, *args|
          send_with_sidekiq_calls << args
          meth.call(*args)
        end

        payload = approval_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['model_properties']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['model_properties']['approvable_id'] = approvable_id
        payload['data']['payload']['model_properties']['reminder'] = true
        payload['data']['payload']['model_properties']['delegatee_id'] = delegatee_user.id
        payload['data']['payload']['associations']['approvable'] = payload['data']['payload']['associations']['approvable'].merge(
          'approvable_type' => 'JourneyRequestActivity',
          'id' => approvable_id,
          'display_id' => approvable_id,
          'workspace_id' => 1
        )
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(send_with_sidekiq_calls.map(&:first)).to include(:notify_approval_member)
        expect(send_with_sidekiq_calls.map(&:first)).to include(:notify_approval_member_delegatee)
      end
    end
  end

  describe 'approval_destroy' do
    it 'consumes message and runs ApprovalDestroyService (no external mocks required for delete path)' do
      allow(account).to receive(:itsm_approval_reversesync?).and_return(true)
      payload = approval_destroy_payload(approval_id: 999)

      expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
    end
  end

  describe 'approval_set_update' do
    before { stub_email_delivery_and_approval_grpc }

    context 'when approvable is Helpdesk::Ticket' do
      it 'consumes message and runs SyncService without error' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        @approval_grpc_approvable_type = 'Helpdesk::Ticket'
        @approval_grpc_approvable_id = ticket.id
        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Helpdesk::Ticket'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = ticket.id
        payload['data']['payload']['action_epoch'] = Time.now.to_f
        allow_any_instance_of(Approval::Record::Base).to receive(:approvable).and_return(ticket)

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is Itil::Change' do
      it 'consumes message and runs SyncService without error' do
        change = create_change
        @approval_grpc_approvable_type = 'Itil::Change'
        @approval_grpc_approvable_id = change.id
        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Itil::Change'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = change.id
        payload['data']['payload']['action_epoch'] = Time.now.to_f
        allow_any_instance_of(Approval::Record::Base).to receive(:approvable).and_return(change)

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end
    end

    context 'when approvable is JourneyRequestActivity' do
      before { seed_jrn_activity_approval_email_notification }
      after { @jrn_activity_approval_notification_created&.destroy }

      it 'consumes message and runs SyncService without error' do
        approvable_id = 1002
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        stub_journey_channel_api(approvable_id: approvable_id)
        allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)

        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = approvable_id
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
      end

      # ApprovalSetCreateAndUpdateService#update_approvable_status calls approvable.set_approval_status(new_status, approval)
      # when new_status != approvable.approval_status. JRA#set_approval_status then calls check_approval_reminders, which
      # schedules or removes the approval reminder (Scheduler::ApprovalReminder) based on reminder_needed? (notifiable?).
      it 'enqueues Scheduler::ApprovalReminder (schedule_task) when status is set to requested' do
        approvable_id = 1002
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        # JRA starts as not_requested (4) so set_approval_status(0, ...) is called and reminder is scheduled
        stub_journey_channel_api(approvable_id: approvable_id, jra_approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
        allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original

        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = approvable_id
        payload['data']['payload']['associations']['approval_chain']['status'] = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] # 0 = requested
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Scheduler::ApprovalReminder,
          hash_including(method: :schedule_task)
        )
      end

      it 'enqueue Scheduler::ApprovalReminder with delete_task when status is set to non-requested (e.g. approved)' do
        approvable_id = 1002
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        # JRA starts as requested (0); set_approval_status(1, ...) is called → notifiable? false → remove_approval_reminder (delete_task), no schedule_task
        stub_journey_channel_api(approvable_id: approvable_id, jra_approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original

        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = approvable_id
        payload['data']['payload']['associations']['approval_chain']['status'] = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] # 1 = approved
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::ApprovalReminder, hash_including(method: :delete_task))
      end

      it 'should not enqueue Scheduler::ApprovalReminder if no any chnage in status' do
        approvable_id = 1002
        @approval_grpc_approvable_type = 'JourneyRequestActivity'
        @approval_grpc_approvable_id = approvable_id
        # JRA starts as requested (0); set_approval_status(1, ...) is called → notifiable? false → remove_approval_reminder (delete_task), no schedule_task
        stub_journey_channel_api(approvable_id: approvable_id, jra_approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(Workflow::Approval::ResumptionHandler).to receive_message_chain(:new, :process_resumption_event)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original

        payload = approval_set_updated.deep_dup
        payload['data']['account_id'] = 1
        payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'JourneyRequestActivity'
        payload['data']['payload']['associations']['approval_chain']['approvable_id'] = approvable_id
        payload['data']['payload']['associations']['approval_chain']['status'] = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] # 1 = requested
        payload['data']['payload']['action_epoch'] = Time.now.to_f

        karafka.produce(payload.to_json)
        consumer.consume

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Scheduler::ApprovalReminder, hash_including(method: :delete_task))
        expect(SidekiqWorker).not_to have_received(:enqueue).with(Scheduler::ApprovalReminder, hash_including(method: :schedule_task))
      end
    end
  end

  describe 'approval_set_create' do
    before { stub_email_delivery_and_approval_grpc }

    it 'consumes message and runs ApprovalSetCreateAndUpdateService without error' do
      payload = approval_set_created.deep_dup
      payload['data']['account_id'] = 1
      payload['data']['payload']['action_epoch'] = Time.now.to_f

      expect { karafka.produce(payload.to_json); consumer.consume }.not_to raise_error
    end
  end

  describe 'EVENT_SERVICE_MAP coverage' do
    it 'maps all allowed payload types to a service class' do
      expect(ApprovalsConsumer::ALLOWED_PAYLOAD_TYPES).to match_array(event_service_map.keys)
    end
  end
end
