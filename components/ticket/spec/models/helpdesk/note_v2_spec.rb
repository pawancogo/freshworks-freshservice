# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::Note, type: :model do
  include GroupHelper
  include TicketHelper
  include NoteHelper

  before_all do
    @account.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  describe '#notify_agents_for_notes' do
    let(:ticket) { create_ticket({ requester_id: user.id, status: 2 }, create_group(@account, { name: 'Support' })) }
    let(:note) do
      create_note(
        source: 2,
        ticket_id: ticket.id,
        user_id: user.id,
        body: 'agent note with recipients',
        to_emails: 'collaborator@example.com'
      )
    end
    let(:e_notification) do
      ticket.workspace.email_notifications.find_by(
        notification_type: Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_TICKETS
      )
    end

    before do
      e_notification&.update!(agent_notification: true)
    end

    after do
      Thread.current[:workflow_trigger_events] = nil
    end

    it 'passes skip_wf_agent_comment_email_failure when workflow thread event is email_delivery_failed' do
      expect(e_notification).to be_present

      Thread.current[:workflow_trigger_events] = { email_delivery_failed: true }

      expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
        :notify_itil_comment,
        e_notification,
        ticket,
        note,
        hash_including(
          notify_emails: note.to_emails,
          current_user_name: note.user.try(:name),
          skip_wf_agent_comment_email_failure: true
        )
      )

      note.send(:notify_agents_for_notes)
    end

    it 'passes skip_wf_agent_comment_email_failure when thread events use string key email_delivery_failed' do
      expect(e_notification).to be_present

      Thread.current[:workflow_trigger_events] = { 'email_delivery_failed' => true }

      expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
        :notify_itil_comment,
        e_notification,
        ticket,
        note,
        hash_including(skip_wf_agent_comment_email_failure: true)
      )

      note.send(:notify_agents_for_notes)
    end

    it 'does not pass skip_wf_agent_comment_email_failure when thread has no email_delivery_failed event' do
      expect(e_notification).to be_present

      Thread.current[:workflow_trigger_events] = { sla_violated: true }

      expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
        :notify_itil_comment,
        e_notification,
        ticket,
        note,
        { notify_emails: note.to_emails, current_user_name: note.user.try(:name) }
      )

      note.send(:notify_agents_for_notes)
    end
  end
end
