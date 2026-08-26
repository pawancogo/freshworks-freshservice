# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::EmailNotifications, type: :model do

  context 'when current account is not a cloned account' do

    before do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ workspace_id: Account.current.workspaces.primary_workspace.display_id })
    end

    it 'does not seed USER_INVITATION_FRESHID when er_invitation_email flag is enabled' do
      expect(Itil::EmailNotification).to receive(:seed_many)
      expect(Itil::EmailNotification).not_to receive(:seed)

      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_invitation_email?).and_return(true)
      described_class.call
    end

    it 'seeds USER_INVITATION_FRESHID under IT workspace when er_invitation_email flag is disabled' do
      expect(Itil::EmailNotification).to receive(:seed_many)
      expect(Itil::EmailNotification).to receive(:seed).with(:account_id, :workspace_id, :notification_type) do |&block|
        obj = OpenStruct.new
        block.call(obj)
        expect(obj.notification_type).to eq(EmailNotification::USER_INVITATION_FRESHID)
        expect(obj.workspace_id).to eq(Account.current.workspaces.primary_workspace.display_id)
      end

      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_invitation_email?).and_return(false)
      described_class.call
    end

    it 'seeds EmailNotifications when cloned_instance_sync_completed is false' do
      expect(Itil::EmailNotification).not_to receive(:seed_many)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(false)
      described_class.call
    end

  end

  context 'DEFAULT_REPLY_TEMPLATE email notification' do
    before do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ workspace_id: Account.current.workspaces.primary_workspace.display_id })
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
    end

    it 'seeds EmailNotifications when mee_reply_using_ai is enabled' do
      allow_any_instance_of(Account).to receive(:mee_reply_using_ai?).and_return(true)
      expect(Itil::EmailNotification).to receive(:seed_many) do |_key1, _key2, _key3, notifications|
        default_reply_notification = notifications.find { |n| n[:notification_type] == EmailNotification::DEFAULT_REPLY_TEMPLATE }
        expect(default_reply_notification[:requester_template]).to eq(Itil::EmailNotificationConstants::TEMPLATE_WITH_CURSOR)
      end
      described_class.call
    end

    it 'seeds EmailNotifications when mee_reply_using_ai is disabled' do
      allow_any_instance_of(Account).to receive(:mee_reply_using_ai?).and_return(false)
      expect(Itil::EmailNotification).to receive(:seed_many) do |_key1, _key2, _key3, notifications|
        default_reply_notification = notifications.find { |n| n[:notification_type] == EmailNotification::DEFAULT_REPLY_TEMPLATE }
        expect(default_reply_notification[:requester_template]).to eq(Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES.first)
      end
      described_class.call
    end
  end

  context 'TICKET_XLA_SCORE_BREACHED email notification (workspace seed payload)' do
    let(:workspace_display_id) { Account.current.workspaces.primary_workspace.display_id }

    before do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ workspace_id: workspace_display_id })
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
    end

    it 'always includes XLA breach row in seed_many payload with agent-only notification for current workspace' do
      expect(Itil::EmailNotification).to receive(:seed_many) do |_key1, _key2, _key3, notifications|
        xla_row = notifications.find { |n| n[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
        expect(xla_row).to be_present
        expect(xla_row[:account_id]).to eq(account.id)
        expect(xla_row[:requester_notification]).to eq(false)
        expect(xla_row[:agent_notification]).to eq(true)
        expect(xla_row[:workspace_id]).to eq(workspace_display_id)
        expect(xla_row[:agent_subject_template]).to eq('XLA breach: Ticket #{{ticket.id}} needs attention')
        expect(xla_row[:agent_template]).to include(
          '{{ticket.xla_score}}', '{{ticket.id}}', '{{ticket.xla_status}}',
          '{{ticket.due_by_hrs}}', '{{helpdesk_name}}', '{{ticket.agent.name}}'
        )
      end
      described_class.call
    end

  end
end
