# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Itsm::UserEmailNotifications, type: :model do

  context 'when current account is not a cloned account' do
    it 'seeds EmailNotifications with GLOBAL_WORKSPACE_DISPLAY_ID when er_invitation_email flag is enabled' do
      expect(Itil::EmailNotification).to receive(:seed_many)

      expect(Itil::EmailNotification).to receive(:seed).with(:account_id, :workspace_id, :notification_type) do |&block|
        obj = OpenStruct.new
        block.call(obj)

        expect(obj.notification_type).to eq(EmailNotification::USER_INVITATION_FRESHID)
        expect(obj.account_id).to eq(account.id)
        expect(obj.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

        # Additional expectations since freshid_org_v2_enabled? is true
        expect(obj.requester_notification).to eq(true)
        expect(obj.requester_template).to eq(Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_template])
        expect(obj.requester_subject_template).to eq(Itil::EmailNotificationConstants::REQUESTER_INVITE_NOTIFICATION[:requester_subject_template])
      end

      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_invitation_email?).and_return(true)
      described_class.call
    end

    it 'seeds EmailNotifications with PRIMARY_WORKSPACE_DISPLAY_ID when er_invitation_email flag is disabled' do
      expect(Itil::EmailNotification).to receive(:seed_many)

      expect(Itil::EmailNotification).to receive(:seed).with(:account_id, :workspace_id, :notification_type) do |&block|
        obj = OpenStruct.new
        block.call(obj)

        expect(obj.notification_type).to eq(EmailNotification::USER_INVITATION_FRESHID)
        expect(obj.account_id).to eq(account.id)
        expect(obj.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_invitation_email?).and_return(false)
      described_class.call
    end

    it 'seeds EmailNotifications when freshid integration not enabled' do
      expect(Itil::EmailNotification).to receive(:seed_many)
      expect(Itil::EmailNotification).not_to receive(:seed)
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(false)
      described_class.call
    end

    it 'seeds EmailNotifications when cloned_instance_sync_completed is false' do
      expect(Itil::EmailNotification).not_to receive(:seed_many)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(false)
      described_class.call
    end

    it 'seeds EmailNotifications when freshid_org_v2_enabled is false' do
      expect(Itil::EmailNotification).to receive(:seed_many)
      expect(Itil::EmailNotification).to receive(:seed).with(:account_id, :workspace_id, :notification_type) do |&block|
        obj = OpenStruct.new
        block.call(obj)
        expect(obj.notification_type).to eq(EmailNotification::USER_INVITATION_FRESHID)
        expect(obj.account_id).to eq(account.id)
        expect(obj.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:er_invitation_email?).and_return(true)
      described_class.call
    end
  end
end
