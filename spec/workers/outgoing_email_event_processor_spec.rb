# frozen_string_literal: true
require 'spec_helper'

describe OutgoingEmailEventProcessor do
  include EmailConfigsHelper
  include TicketHelper
  include NoteHelper
  setup :activate_authlogic

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :outgoing_email_event_processor }

  describe 'Outgoing Email Failure Event' do

    it 'should process the ticket notification email failure event' do
      ticket = create_ticket
      message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }
      record = ticket.outgoing_email_failures.where(failable_id: ticket.id).first
      expect(record).to be_an_instance_of OutgoingEmailFailure
      assert_equal message[:to_email], record.email
      assert_equal EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.key(message[:email_type]), record.email_type
      assert_equal EmailFailureConstants::DROPPED_CATEGORY[message[:internal_code]], record.failure_reason
      assert_equal true, ticket.reload.email_notification_failure?
    ensure
    end

    it 'should not process the ticket email failure event when unsupported internal code paas in the event' do
      ticket = create_ticket(requester_id: @account.all_users.find_by(email: Helpdesk::EMAIL[:default_requester_email]).id)
      message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
      message[:internal_code] = 'FW.SMTP.OUT.0.000' # not supported internal code
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }
      assert_equal 0, ticket.outgoing_email_failures.where(failable_id: ticket.id).count
    ensure
    end

    it 'should not process the ticket email failure event with fs internal email' do
      ticket = create_ticket(requester_id: @account.all_users.find_by(email: Helpdesk::EMAIL[:default_requester_email]).id)
      message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }
      assert_equal 0, ticket.outgoing_email_failures.where(failable_id: ticket.id).count
    ensure
    end

    it 'should not process the duplicate record for ticket notification email failure' do
      ticket = create_ticket
      ticket.outgoing_email_failures.create({ email_type: 4, email: ticket.requester.email, failure_reason: 'invalid_email_dropped' })
      assert_equal 1, ticket.outgoing_email_failures.size
      message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'commented_by_agent' })
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }
      assert_equal 1, ticket.outgoing_email_failures.size
    ensure
    end

    it 'should process the ticket conversation email failure event' do
      ticket = create_ticket
      note = create_note({source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], ticket_id: ticket.id, user_id: @agent.id})
      message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: note.id, to_email: ticket.requester.email, email_type: 'reply' })
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }
      record = note.outgoing_email_failures.where(failable_id: note.id).first
      expect(record).to be_an_instance_of OutgoingEmailFailure
      assert_equal message[:to_email], record.email
      assert_equal EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.key(message[:email_type]), record.email_type
      assert_equal EmailFailureConstants::DROPPED_CATEGORY[message[:internal_code]], record.failure_reason
      assert_equal true, note.reload.email_conversation_failure?
      assert_equal true, ticket.reload.email_failure?
    ensure
    end

    describe 'integration: outgoing email failure workflow enqueue' do
      def track_workflow_process_execution_enqueues
        @workflow_process_execution_payloads = []
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker_class, payload|
          @workflow_process_execution_payloads << payload if worker_class == Workflow::ProcessExecution
        end
      end

      after do
        Account.current.clear_er_system_events! if Account.current.er_system_events?
      end

      context 'when er system events are enabled' do
        before do
          @account.make_current
          Account.current.enable_er_system_events!
          track_workflow_process_execution_enqueues
        end

        it 'enqueues Workflow::ProcessExecution with the ticket as workflow entity for notification email failure' do
          ticket = create_ticket
          message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
          Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }

          record = ticket.outgoing_email_failures.find_by(failable_id: ticket.id, failable_type: 'Helpdesk::Ticket')
          expect(record).to be_present
          expect(record.send(:workflow_entity_for_ticket)).to eq(ticket)

          expect(@workflow_process_execution_payloads.size).to eq(1)
          expect(@workflow_process_execution_payloads.first).to include(
            mod_class: 'Helpdesk::Ticket',
            mod_id: ticket.id,
            system_event: true,
            current_events: hash_including(email_delivery_failed: true)
          )
        end

        it 'enqueues Workflow::ProcessExecution with the ticket as workflow entity when failable is a conversation note' do
          ticket = create_ticket
          note = create_note({ source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], ticket_id: ticket.id, user_id: @agent.id })
          message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: note.id, to_email: ticket.requester.email, email_type: 'reply' })
          Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }

          record = note.outgoing_email_failures.find_by(failable_id: note.id, failable_type: 'Helpdesk::Note')
          expect(record).to be_present
          expect(record.send(:workflow_entity_for_ticket)).to eq(ticket)

          expect(@workflow_process_execution_payloads.size).to eq(1)
          expect(@workflow_process_execution_payloads.first).to include(
            mod_class: 'Helpdesk::Ticket',
            mod_id: ticket.id,
            system_event: true
          )
        end

        it 'persists the failure but does not enqueue workflow when email_context is wf_agent_comment_email' do
          ticket = create_ticket
          message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' }).merge(
            EmailFailureConstants::EMAIL_CONTEXT_PAYLOAD_KEY => 'wf_agent_comment_email'
          )
          Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }

          record = ticket.outgoing_email_failures.find_by(failable_id: ticket.id, failable_type: 'Helpdesk::Ticket')
          expect(record).to be_present
          expect(@workflow_process_execution_payloads).to be_empty
        end

        it 'skips workflow execution when an earlier failure already recorded the same ticket and delivery outcome' do
          ticket = create_ticket
          ticket.outgoing_email_failures.create!(
            email_type: EmailNotification::NEW_TICKET,
            email: 'earlier-failure-recipient@example.com',
            failure_reason: 'invalid_email_dropped'
          )
          @workflow_process_execution_payloads.clear

          message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
          Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }

          expect(ticket.reload.outgoing_email_failures.count).to eq(2)
          expect(@workflow_process_execution_payloads).to be_empty
        end
      end

      context 'when er system events are disabled' do
        before do
          @account.make_current
          Account.current.clear_er_system_events!
          track_workflow_process_execution_enqueues
        end

        it 'persists notification email failure but does not enqueue workflow' do
          ticket = create_ticket
          message = outgoing_email_failure_params({ ticket_id: ticket.display_id, note_id: nil, to_email: ticket.requester.email, email_type: 'new_ticket' })
          Sidekiq::Testing.inline! { SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message) }

          expect(ticket.outgoing_email_failures.find_by(failable_id: ticket.id)).to be_present
          expect(@workflow_process_execution_payloads).to be_empty
        end
      end
    end

    describe 'ticket workflow entity for outgoing email failures' do
      before { @account.make_current }

      it 'does not resolve a ticket when the failure is not associated to a failable yet' do
        failure = OutgoingEmailFailure.new(
          account_id: @account.id,
          email_type: EmailNotification::NEW_TICKET,
          email: 'pending@example.com',
          failure_reason: 'invalid_email_dropped'
        )
        expect(failure.send(:workflow_entity_for_ticket)).to be_nil
      end
    end

  end
end
