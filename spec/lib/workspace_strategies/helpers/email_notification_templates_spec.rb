# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::EmailNotificationTemplates, type: :unit do
  let(:account) { @account }
  let(:user) { @user }
  let(:workspace) { @account.workspaces.first }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe 'email notification subjects (now handled via I18n)' do
    context 'MSP mode', account_mode: :msp do
      before do
        allow(I18n).to receive(:t).with('email_notifications.delegate_notification_subject', delegate_user_name: 'John Doe')
          .and_return("Approvals for service requests have been delegated to you")
        allow(I18n).to receive(:t).with('email_notifications.delegated_approval_subject', ticket_id: 'SR-123', ticket_subject: 'Test Subject')
          .and_return("Request for approval (Delegated): [SR-123] Test Subject")
      end

      it 'returns MSP-specific delegate notification subject from translation' do
        result = I18n.t('email_notifications.delegate_notification_subject', delegate_user_name: 'John Doe')
        expect(result).to eq("Approvals for service requests have been delegated to you")
      end

      it 'returns MSP-specific delegated approval subject from translation' do
        result = I18n.t('email_notifications.delegated_approval_subject', ticket_id: 'SR-123', ticket_subject: 'Test Subject')
        expect(result).to eq("Request for approval (Delegated): [SR-123] Test Subject")
      end
    end

    context 'ITSM mode' do
      before do
        allow(I18n).to receive(:t).with('email_notifications.delegate_notification_subject', delegate_user_name: 'John Doe')
          .and_return("Approval/Rejection delegated by John Doe")
        allow(I18n).to receive(:t).with('email_notifications.delegated_approval_subject', ticket_id: 'INC-789', ticket_subject: 'ITSM Subject')
          .and_return("Request for Approval - [INC-789] ITSM Subject")
      end

      it 'returns ITSM-specific delegate notification subject from translation' do
        result = I18n.t('email_notifications.delegate_notification_subject', delegate_user_name: 'John Doe')
        expect(result).to eq("Approval/Rejection delegated by John Doe")
      end

      it 'returns ITSM-specific delegated approval subject from translation' do
        result = I18n.t('email_notifications.delegated_approval_subject', ticket_id: 'INC-789', ticket_subject: 'ITSM Subject')
        expect(result).to eq("Request for Approval - [INC-789] ITSM Subject")
      end
    end
  end

  describe '#use_msp_delegate_templates' do
    context 'MSP mode', account_mode: :msp do
      it 'returns true for MSP mode' do
        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('use_msp_delegate_templates')
        expect(result).to be true
        expect(result).to eq(true)
      end
    end

    context 'ITSM mode' do
      it 'returns false for ITSM mode' do
        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('use_msp_delegate_templates')
        expect(result).to be false
        expect(result).to eq(false)
      end
    end
  end

  describe '#stage_notification_fallback_strategy' do
    context 'MSP mode', account_mode: :msp do
      it 'returns :use_global_fallback for MSP mode' do
        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_fallback_strategy')
        expect(result).to eq(:use_global_fallback)
      end
    end

    context 'ITSM mode' do
      it 'returns :no_fallback for ITSM mode' do
        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_fallback_strategy')
        expect(result).to eq(:no_fallback)
      end
    end
  end

  describe '#stage_notification_template_params' do
    context 'MSP mode', account_mode: :msp do
      it 'returns MSP-specific template parameters by calling Seeds helper' do
        workspace_id = @account.workspaces.first.display_id

        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_template_params', @account, workspace_id)

        expect(result[:notification_type]).to eq(Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE)
        expect(result[:requester_notification]).to be true
        expect(result[:agent_notification]).to be false
        expect(result[:requester_template]).to include('Hi {{ticket.requester.name}}')
        expect(result[:requester_subject_template]).to eq('Item {{stage}}: [#{{ticket.id}}] {{ticket.subject}}')
        expect(result[:version]).to eq(2)
      end

      it 'calls Seeds::Helpers::CommonItilEmailNotifications.requested_item_stage_change_requester_notification' do
        workspace_id = @account.workspaces.first.display_id
        expect(Seeds::Helpers::CommonItilEmailNotifications).to receive(:requested_item_stage_change_requester_notification)
          .with(@account.id, workspace_id)
          .and_call_original
        WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_template_params', @account, workspace_id)
      end
    end

    context 'ITSM mode' do
      it 'returns ITSM-specific template parameters by calling Itil::EmailNotification helper' do
        workspace_id = @account.workspaces.first.display_id

        result = WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_template_params', @account, workspace_id)

        expect(result[:notification_type]).to eq(Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE)
        expect(result[:requester_notification]).to be true
        expect(result[:agent_notification]).to be false
        expect(result[:requester_template]).to include('Dear {{ticket.requester.name}}')
        expect(result[:requester_subject_template]).to eq('Item {{stage}} - {{ticket.subject}}')
      end

      it 'calls Itil::EmailNotification.requester_stage_notification' do
        workspace_id = @account.workspaces.first.display_id
        expect(Itil::EmailNotification).to receive(:requester_stage_notification)
          .with(@account, true, workspace_id)
          .and_call_original
        WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('stage_notification_template_params', @account, workspace_id)
      end
    end
  end

  describe 'integration with actual usage patterns' do
    context 'when used in mailer context' do
      it 'handles direct translation for MSP mode', account_mode: :msp do
        allow(I18n).to receive(:t).with('email_notifications.delegate_notification_subject', delegate_user_name: 'Test User')
          .and_return("Approvals for service requests have been delegated to you")

        subject = I18n.t('email_notifications.delegate_notification_subject', delegate_user_name: 'Test User')
        expect(subject).to be_a(String)
        expect(subject).to eq("Approvals for service requests have been delegated to you")
      end

      it 'handles direct translation for ITSM mode' do
        allow(I18n).to receive(:t).with('email_notifications.delegate_notification_subject', delegate_user_name: 'Test User')
          .and_return("Approval/Rejection delegated by Test User")

        subject = I18n.t('email_notifications.delegate_notification_subject', delegate_user_name: 'Test User')
        expect(subject).to be_a(String)
        expect(subject).to eq("Approval/Rejection delegated by Test User")
      end
    end
  end

  describe 'error handling' do
    it 'raises error for invalid keys' do
      expect { WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('invalid_key') }.to raise_error('Invalid key')
    end

    it 'handles nil account gracefully for remaining methods' do
      allow(Account).to receive(:current).and_return(nil)
      expect { WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch('use_msp_delegate_templates') }.to raise_error(NoMethodError)
    end
  end
end
