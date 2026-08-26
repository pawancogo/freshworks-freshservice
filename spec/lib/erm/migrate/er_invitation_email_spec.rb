# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::ErInvitationEmail, type: :unit do
  let(:invitation_email_type) { described_class::INVITATION_EMAIL }

  describe '.post_execute!' do
    context 'when er_invitation_email flag is enabled' do
      before do
        allow(Account.current).to receive(:er_invitation_email?).and_return(true)
      end

      it 'deletes email notifications with workspace_id other than 2 and updates workspace_id 2 to 1' do
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 2,
          requester_notification: false,
          agent_notification: true
        )
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 3,
          requester_notification: false,
          agent_notification: true
        )
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 4,
          requester_notification: false,
          agent_notification: true
        )

        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(3)

        result = described_class.post_execute!

        expect(result).to be true
        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(1)
        expect(@account.email_notifications.where(notification_type: invitation_email_type).first.workspace_id).to eq(1)
      end

      it 'handles case when no notification with workspace_id 2 exists' do
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 3,
          requester_notification: false,
          agent_notification: true
        )

        result = described_class.post_execute!

        expect(result).to be true
        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(0)
      end

      it 'returns true when no notifications exist' do
        result = described_class.post_execute!
        expect(result).to be true
      end

      it 'is idempotent and does not delete workspace_id 1 if migration runs again' do
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 2,
          requester_notification: false,
          agent_notification: true
        )
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 3,
          requester_notification: false,
          agent_notification: true
        )

        result = described_class.post_execute!
        expect(result).to be true
        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(1)
        expect(@account.email_notifications.where(notification_type: invitation_email_type).first.workspace_id).to eq(1)

        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 5,
          requester_notification: false,
          agent_notification: true
        )

        result = described_class.post_execute!
        expect(result).to be true
        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(1)
        expect(@account.email_notifications.where(notification_type: invitation_email_type).first.workspace_id).to eq(1)
      end

      it 'skips update if workspace_id 1 already exists (migration already completed)' do
        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 1,
          requester_notification: false,
          agent_notification: true
        )

        Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 3,
          requester_notification: false,
          agent_notification: true
        )

        result = described_class.post_execute!

        expect(result).to be true
        expect(@account.email_notifications.where(notification_type: invitation_email_type).count).to eq(1)
        expect(@account.email_notifications.where(notification_type: invitation_email_type).first.workspace_id).to eq(1)
      end
    end

    context 'when er_invitation_email flag is disabled' do
      before do
        allow(Account.current).to receive(:er_invitation_email?).and_return(false)
      end

      it 'skips migration and returns false' do
        notification = Itil::EmailNotification.create!(
          account_id: @account.id,
          notification_type: invitation_email_type,
          workspace_id: 2,
          requester_notification: false,
          agent_notification: true
        )

        result = described_class.post_execute!

        expect(result).to be false
        expect(notification.workspace_id).to eq(2)
      end
    end
  end
end
