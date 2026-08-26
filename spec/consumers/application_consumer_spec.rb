# frozen_string_literal: true

require 'rails_helper'
require 'helpers/payloads/construct_payload_helper'
require 'middleware/karafka/configuration'
require 'middleware/karafka/thread_data'
require 'middleware/karafka/logging'
require 'middleware/karafka/multitenancy'

RSpec.describe ApplicationConsumer, type: :consumer do
  include ::Payloads::ConstructPayloadHelper
  include ::Ticket::TicketsTestHelper
  include Itil::ChangeHelper

  before_all do
    Karafka::App.routes.clear
    Karafka::App.routes.draw do
      topic 'random-dev-default-topic' do
        consumer ApprovalsConsumer
      end
    end
  end

  after(:all) do
    # Clear the routes after all tests complete
    Karafka::App.routes.clear
  end

  describe '#consume' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.find_by_id(1) }

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
      allow(account).to receive(:parallel_approvals?).and_return(false)
      allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return([])
    end

    describe '#consume' do
      describe '#when the approval is being created' do
        it '#approvable is helpdesk_ticket' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notify_watchers).and_call_original
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it '#approvable is purchase order' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Pom::PurchaseOrder'
            hsh['data']['payload']['model_properties']['approvable_id'] = '1'
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).not_to receive(:call).and_call_original
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it '#approvable is itil_change' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          change = create_change
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Itil::Change'
            hsh['data']['payload']['associations']['approvable']['id'] = change.id
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notify_watchers).and_call_original
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it '#approvable is helpdesk_ticket #when actor is not present' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
            hsh['data']['payload']['actor'] = nil
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notify_watchers)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it 'default template' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
            hsh['data']['payload']['model_properties']['approvable_id'] = ticket.id
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
          end
          data = double('Data', response: { approval: approval_payload['data']['payload']['model_properties'], placeholders: {} }, success?: true)
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(data)
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notify_watchers).and_call_original
          Sidekiq::Testing.inline! do
            karafka.produce(approval_payload.to_json)
            consumer.consume
          end
        end

        it 'non default template' do
          # TODO : Needs to be addressed fully once workflow is implemented
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          allow(account).to receive(:parallel_approvals?).and_return(true)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
            hsh['data']['payload']['model_properties']['approvable_id'] = ticket.id
            hsh['data']['payload']['model_properties']['default_template'] = Workflow::Constants::NOT_DEFAULT_TEMPLATE
            hsh['data']['payload']['model_properties']['description'] = 'description'
            hsh['data']['payload']['model_properties']['subject'] = 'subject'
            hsh['data']['payload']['model_properties']['from'] = 'sdsd@freshmail.com'
          end
          data = double('Data', response: { approval: approval_payload['data']['payload']['model_properties'], placeholders: {} }, success?: true)
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(data)
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notifying_approval_members).and_call_original
          expect(Itil::Notifier).to receive(:notify_approval_member_for_non_default_template)
          Sidekiq::Testing.inline! do
            karafka.produce(approval_payload.to_json)
            consumer.consume
          end
        end

        it 'consumer failure case' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = nil
          karafka.produce(approval_payload)
          expect do
            consumer.consume
          end.to raise_error(StandardError)
        end

        it '#unsupported_approvable' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(::Karafka::Approval::ApprovalCreateService).to receive(:supported_approvables).and_return(false)
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_id'] = '1'
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(::Karafka::Approval::ApprovalCreateService).not_to receive(:trigger_mail_notifications)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end

      describe '#when the approval is being updated' do
        it '#approvable is helpdesk_ticket' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_updated.tap { |hsh| hsh['data']['account_id'] = 1 }
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalUpdateService).to receive(:notify_watchers)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it '#approvable is itil_change' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_updated.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Itil::Change'
            hsh['data']['payload']['model_properties']['approvable_id'] = '1'
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalUpdateService).to receive(:notify_watchers)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end

        it '#unsupported_approvable' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          allow_any_instance_of(::Karafka::Approval::ApprovalUpdateService).to receive(:supported_approvables).and_return(false)
          approval_payload = approval_updated.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(::Karafka::Approval::ApprovalUpdateService).not_to receive(:trigger_mail_notifications)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end

      context 'when data needs to be fetched from approval service' do
        it '#approvable is itil_change' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(
            double(response: { cab_selected_members: [1, 2] })
          )
          allow_any_instance_of(Itil::Notifier).to receive(:collect_required_fields).and_return(['cab_selected_members'])
          change = create_change
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Itil::Change'
            hsh['data']['payload']['associations']['approvable']['id'] = change.id
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::ApprovalCreateService).to receive(:notify_watchers).and_call_original
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end
    end

    describe '#logging' do
      describe '#when pass is 1' do
        it 'prints the structured log with pass 1' do
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
            hsh['data']['payload']['associations']['approvable']['id'] = ticket.id
          end
          expect(FsLogger).to receive(:karafka).at_least(:once)
          karafka.produce(payload.to_json)
          consumer.consume
        end
      end
    end

    context 'when invoked' do
      it '#allowed_payload_types' do
        expect { described_class.new.send(:allowed_payload_types) }.to raise_error(NotImplementedError)
      end

      it 'raises error when consume_message is called' do
        expect { described_class.new.send(:consume_message) }.to raise_error(NotImplementedError)
      end
    end

    context 'when account is blank' do
      before do
        allow(Account).to receive(:find_by).with(id: '1').and_return(nil)
      end

      it 'does not call consume_message' do
        expect_any_instance_of(described_class).not_to receive(:consume_message)
        consumer.consume
      end
    end

    context 'when approval set is updated' do
      before(:each) do
        User.reset_current
      end

      it '#approvable is helpdesk_ticket' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval_set_update_payload = approval_set_updated
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(ticket)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end

      it '#approval is blank' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        approval_set_update_payload = approval_set_updated
        allow_any_instance_of(::Approval::Record::Base).to receive(:call).and_return(nil)
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status)
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).not_to receive(:fetch_approvable)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end

      it '#approvable status is same as approval set status' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_status).and_return(1)
        allow_any_instance_of(::Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:fetch_approvable).and_return(ticket)
        approval_set_update_payload = approval_set_updated
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(Helpdesk::Ticket).not_to receive(:set_approval_status)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end

      it '#when approval is not found' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['model_properties']['current_approval'] = nil
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end

      it '#approvable is helpdesk_ticket, ticket approval status is changed and approval approved notification is sent for ticket' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_id'] = ticket.id
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(ticket)
        allow(Itil::Notifier).to receive(:notify_approval_process).and_call_original
        allow(Itil::Notifier).to receive(:notify_approval_to_requester).and_call_original
        expect(Itil::Notifier).to receive(:notify_approval_process).once
        expect(Itil::Notifier).to receive(:notify_approval_to_requester).once

        karafka.produce(approval_set_update_payload.to_json)
        Sidekiq::Testing.inline! do
          consumer.consume
        end
      end

      it '#approvable is itil_change, change approval status is changed and approval approved notification is sent for change', testID: '61641356' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        change = create_change
        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Itil::Change'
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_id'] = change.id
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(change)
        allow(Itil::Notifier).to receive(:notify_approval_process).and_call_original
        allow(Itil::Notifier).to receive(:notify_approval_to_requester).and_call_original
        expect(Itil::Notifier).to receive(:notify_approval_process).once
        expect(Itil::Notifier).to receive(:notify_approval_to_requester).once

        karafka.produce(approval_set_update_payload.to_json)
        Sidekiq::Testing.inline! do
          consumer.consume
        end
      end

      it '#approvable is itil_change, change approval status is changed and approval rejected notification is sent for change', testID: %w(61641357 61682718) do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        change = create_change
        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Itil::Change'
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_id'] = change.id
        approval_set_update_payload['data']['payload']['model_properties']['current_approval']['status'] = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(change)
        allow(Itil::Notifier).to receive(:notify_approval_process).and_call_original
        allow(Itil::Notifier).to receive(:notify_approval_to_requester).and_call_original
        expect(Itil::Notifier).to receive(:notify_approval_process).once
        expect(Itil::Notifier).to receive(:notify_approval_to_requester).once

        karafka.produce(approval_set_update_payload.to_json)
        Sidekiq::Testing.inline! do
          consumer.consume
        end
      end

      it '#approvable is post_incident_report, PIR processing is skipped and logged' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>PIR Content</p>' }.to_json)

        Current::MajorIncident.mim_event!
        ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
        post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)

        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Helpdesk::PostIncidentReport'
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_id'] = post_incident_report.id

        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(post_incident_report)

        # Expect the PIR-specific log message (allow other log calls)
        expect(Rails.logger).to receive(:info).with('KARAFKA ApprovalSetCreateAndUpdateService - SKIPPING PIR: PIR approvals are handled by Channel API only').and_call_original
        allow(Rails.logger).to receive(:info).and_call_original

        # Expect that set_approval_status is NOT called for PIR
        expect(post_incident_report).not_to receive(:set_approval_status)

        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end

      it 'Should not set current user when the payload has system user and the event is approval_set_update' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        change = create_change
        approval_set_update_payload = approval_set_updated
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_type'] = 'Itil::Change'
        approval_set_update_payload['data']['payload']['associations']['approval_chain']['approvable_id'] = change.id
        approval_set_update_payload['data']['payload']['model_properties']['current_approval']['status'] = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
        approval_set_update_payload['data']['payload']['actor']['id'] = Account.current.system_user_from_cache.id
        approval_set_update_payload['data']['payload']['actor']['name'] = 'System'
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(change)
        allow(Itil::Notifier).to receive(:notify_approval_process).and_call_original
        allow(Itil::Notifier).to receive(:notify_approval_to_requester).and_call_original
        expect(Itil::Notifier).to receive(:notify_approval_process).once
        expect(Itil::Notifier).to receive(:notify_approval_to_requester).once
        karafka.produce(approval_set_update_payload.to_json)
        Sidekiq::Testing.inline! do
          consumer.consume
        end
      end
    end

    context 'when approval set is created' do
      it '#approvable is helpdesk_ticket' do
        ticket = Helpdesk::Ticket.find_by(id: 1)
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        approval_set_create_payload = approval_set_created
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        karafka.produce(approval_set_create_payload.to_json)
        consumer.consume
        expect(ticket.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      end
    end
  end

  describe '#consume : parallel_approvals' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.find_by_id(1) }

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
    end

    context 'Entity not available' do
      it '#approvable is not available' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(account).to receive(:parallel_approvals?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval_set_update_payload = approval_set_updated
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Chain::Base).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(nil)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
        expect(ticket.approval_status).to be(4)
      end

      it '#current_approval nil and ticket not available in DB' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(account).to receive(:parallel_approvals?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval_set_update_payload = {'data' => {'service' => 'freshservice', 'account_id' => '1', 'pod' => 'poduseast1', 'region' => 'us-east-1', 'payload_type' => 'approval_set_update', 'payload_version' => '1.0.0', 'payload' => {'accept' => true, 'mkp_accept' => nil, 'model' => nil, 'actor' => {'id' => 1, 'name' => 'Support', 'type' => 0}, 'action' => nil, 'action_epoch' => 1744382335.976565, 'event_timestamp' => '2024-09-11T03:29:24.884Z', 'changes' => {'model_changes' => {'status' => [0, 1], 'approval_status' => [0, 1]}}, 'uuid' => '0b3e86a46fee11ef9f8c7ee2df379739-wf_approval_event_trigger', 'account_full_domain' => 'localhost.freshservice-dev.com', 'product_push_timestamp' => '2024-09-11T08:59:25+05:30', 'event_info' => {'ip_address' => nil, 'message_uuid' => nil}, 'model_properties' => {'id' => 1, 'wf_event_id' => 1, 'config_type' => 1, 'user_id' => 1, 'status' => 1, 'name' => 'Approval Set 1', 'current_approval' => nil}, 'associations' => {'approval_chain' => {'id' => 1, 'status' => 1, 'config_type' => 1, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'approval_sets' => [{'id' => 1, 'wf_event_id' => 1, 'status' => 1}, {'id' => 2, 'wf_event_id' => 1, 'status' => 0}, {'id' => 3, 'wf_event_id' => nil, 'status' => 1}]}}}}}
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Chain::Base).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        allow(Helpdesk::Ticket).to receive(:find_by).and_return(nil)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
        expect(ticket.approval_status).to be(4)
      end

      it '#current_approval is nil' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(account).to receive(:parallel_approvals?).and_return(true)
        approval_set_update_payload = {'data' => {'service' => 'freshservice', 'account_id' => '1', 'pod' => 'poduseast1', 'region' => 'us-east-1', 'payload_type' => 'approval_set_update', 'payload_version' => '1.0.0', 'payload' => {'accept' => true, 'mkp_accept' => nil, 'model' => nil, 'actor' => {'id' => 1, 'name' => 'Support', 'type' => 0}, 'action' => nil, 'action_epoch' => 1744382335.976565, 'event_timestamp' => '2024-09-11T03:29:24.884Z', 'changes' => {'model_changes' => {'status' => [0, 1], 'approval_status' => [0, 1]}}, 'uuid' => '0b3e86a46fee11ef9f8c7ee2df379739-wf_approval_event_trigger', 'account_full_domain' => 'localhost.freshservice-dev.com', 'product_push_timestamp' => '2024-09-11T08:59:25+05:30', 'event_info' => {'ip_address' => nil, 'message_uuid' => nil}, 'model_properties' => {'id' => 1, 'wf_event_id' => 1, 'config_type' => 1, 'user_id' => 1, 'status' => 1, 'name' => 'Approval Set 1', 'current_approval' => nil}, 'associations' => {'approval_chain' => {'id' => 1, 'status' => 1, 'config_type' => 1, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'approval_sets' => [{'id' => 1, 'wf_event_id' => 1, 'status' => 1}, {'id' => 2, 'wf_event_id' => 1, 'status' => 0}, {'id' => 3, 'wf_event_id' => nil, 'status' => 1}]}}}}}
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Chain::Base).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
      end
    end
  end

  describe '#consume : parallel_approvals' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.fetch_by_id(1) }

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
    end

    context 'when approval set is updated' do
      it 'should not update ticket approval status through karafka' do
        allow(account).to receive(:approvals_writes_to_service?).and_return(true)
        allow(account).to receive(:parallel_approvals?).and_return(true)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval_set_update_payload = approval_set_updated
        expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
        expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
        expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Chain::Base).to receive(:call).and_call_original
        expect_any_instance_of(Karafka::Approval::ApprovalSetCreateAndUpdateService).to receive(:update_approvable_status).and_call_original
        expect_any_instance_of(::Approval::Record::Base).to receive(:approvable).and_return(ticket)
        karafka.produce(approval_set_update_payload.to_json)
        consumer.consume
        expect(ticket.approval_status).to be(4)
      end
    end
  end

  describe '#middleware' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.find_by_id(1) }

    before do
      account.make_current
    end

    describe '#multitenancy and configuration' do
      context '#when service does not start with freshservice' do
        it '#should not call SyncService consumer' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = 1
            hsh['data']['service'] = 'bla-bla'
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).not_to receive(:call)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end

      context '#when account id is blank' do
        it '#should not call SyncService consumer' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['account_id'] = ''
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).not_to receive(:call)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end

      context '#when payload is not supported' do
        it '#should not call SyncService consumer' do
          allow(account).to receive(:approvals_writes_to_service?).and_return(true)
          approval_payload = approval_created.tap do |hsh|
            hsh['data']['payload_type'] = 'unsupported-payload'
          end
          expect_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
          expect_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
          expect_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
          expect_any_instance_of(Karafka::Approval::SyncService).not_to receive(:call)
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end
      end

      context '#configuration' do
        it '#should be able to configure' do
          before = ::Middleware::Karafka::Configuration.server_middlewares.size
          ::Middleware::Karafka::Configuration.configure do |config|
            config.server_middlewares << 'test'
          end
          after = ::Middleware::Karafka::Configuration.server_middlewares.size
          expect(before + 1).to eq(after)
          ::Middleware::Karafka::Configuration.server_middlewares.pop
          original = ::Middleware::Karafka::Configuration.server_middlewares.size
          expect(before).to eq(original)
        end
      end
    end
  end

  describe '#consume error handling with retries' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.fetch_by_id(1) }
    let(:approval_payload) do
      approval_created.tap do |hsh|
        hsh['data']['account_id'] = 1
      end
    end

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
      allow(account).to receive(:approvals_writes_to_service?).and_return(true)
      # Allow run_middlewares to call the block, which will then call process_message
      allow_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
      # Force an error in process_message to trigger the rescue block
      allow_any_instance_of(described_class).to receive(:process_message).and_raise(StandardError.new('Test error'))
    end

    context 'when retrying? is true and attempt >= max_retries' do
      let(:pause_tracker) { double('PauseTracker') }
      let(:coordinator_double) do
        double('Coordinator', pause_tracker: pause_tracker).tap do |coord|
          allow(coord).to receive(:seek_offset=)
        end
      end

      before do
        allow_any_instance_of(described_class).to receive(:retrying?).and_return(true)
        allow_any_instance_of(described_class).to receive(:attempt).and_return(3)
        allow_any_instance_of(described_class).to receive(:max_retries).and_return(3)
        allow(pause_tracker).to receive(:reset)
        allow(Rails.logger).to receive(:error).and_call_original
      end

      it 'calls log_and_mark_error_message and executes its body' do
        # Stub coordinator after consumer is created to avoid interfering with Karafka initialization
        allow(consumer).to receive(:coordinator).and_return(coordinator_double)
        allow(consumer).to receive(:mark_as_consumed)
        expect(Rails.logger).to receive(:error).with(/Error message marked as consumed - topic:/)
        expect(pause_tracker).to receive(:reset).once
        expect(consumer).to receive(:mark_as_consumed).once
        expect do
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end.to raise_error(StandardError, 'Test error')
      end
    end

    context 'when retrying? is false' do
      before do
        allow_any_instance_of(described_class).to receive(:retrying?).and_return(false)
        allow_any_instance_of(described_class).to receive(:attempt).and_return(3)
        allow_any_instance_of(described_class).to receive(:max_retries).and_return(3)
      end

      it 'does not call log_and_mark_error_message' do
        expect_any_instance_of(described_class).not_to receive(:log_and_mark_error_message)
        expect do
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end.to raise_error(StandardError, 'Test error')
      end
    end

    context 'when attempt < max_retries' do
      before do
        allow_any_instance_of(described_class).to receive(:retrying?).and_return(true)
        allow_any_instance_of(described_class).to receive(:attempt).and_return(2)
        allow_any_instance_of(described_class).to receive(:max_retries).and_return(3)
      end

      it 'does not call log_and_mark_error_message' do
        expect_any_instance_of(described_class).not_to receive(:log_and_mark_error_message)
        expect do
          karafka.produce(approval_payload.to_json)
          consumer.consume
        end.to raise_error(StandardError, 'Test error')
      end
    end
  end

  describe '#process_message retry logging' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    let(:account) { Account.fetch_by_id(1) }
    let(:approval_payload) do
      approval_created.tap do |hsh|
        hsh['data']['account_id'] = 1
        hsh['data']['payload']['model_properties']['approvable_type'] = 'Helpdesk::Ticket'
        hsh['data']['payload']['associations']['approvable']['id'] = 1
      end
    end

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
      allow(account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(described_class).to receive(:run_middlewares).and_call_original
      allow_any_instance_of(Middleware::Karafka::ThreadData).to receive(:call).and_call_original
      allow_any_instance_of(Middleware::Karafka::Logging).to receive(:call).and_call_original
      allow_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:call).and_call_original
      allow_any_instance_of(Karafka::Approval::SyncService).to receive(:call).and_call_original
    end

    context 'when retrying? is true' do
      before do
        allow_any_instance_of(described_class).to receive(:retrying?).and_return(true)
        allow_any_instance_of(described_class).to receive(:attempt).and_return(2)
        allow(Rails.logger).to receive(:info).and_call_original
      end

      it 'logs the retry attempt message' do
        expect(Rails.logger).to receive(:info).with(/Retry attempt 2 of message in topic:/)
        karafka.produce(approval_payload.to_json)
        consumer.consume
      end
    end

    context 'when retrying? is false' do
      before do
        allow_any_instance_of(described_class).to receive(:retrying?).and_return(false)
        allow(Rails.logger).to receive(:info).and_call_original
      end

      it 'does not log the retry attempt message' do
        expect(Rails.logger).not_to receive(:info).with(/Retry attempt/)
        karafka.produce(approval_payload.to_json)
        consumer.consume
      end
    end
  end

  describe '#max_retries' do
    subject(:consumer) { karafka.consumer_for('random-dev-default-topic') }

    context 'when topic has dead_letter_queue configured' do
      let(:dead_letter_queue) { double('DeadLetterQueue', max_retries: 5) }
      let(:topic_with_dlq) { double('Topic', dead_letter_queue: dead_letter_queue) }

      it 'returns the max_retries from dead_letter_queue' do
        allow(consumer).to receive(:topic).and_return(topic_with_dlq)
        expect(consumer.send(:max_retries)).to eq(5)
      end
    end

    context 'when topic does not have dead_letter_queue configured' do
      let(:topic_without_dlq) { double('Topic', dead_letter_queue: nil) }

      it 'returns the default value of 0' do
        allow(consumer).to receive(:topic).and_return(topic_without_dlq)
        expect(consumer.send(:max_retries)).to eq(0)
      end
    end
  end

end
