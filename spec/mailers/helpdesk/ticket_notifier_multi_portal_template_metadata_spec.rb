# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Helpdesk::TicketNotifier, type: :mailer do
  include TicketHelper

  let(:test_ticket) { create_ticket(cc_emails: ['andrea@freshservice.com']) }
  let(:to_emails) { [Faker::Internet.email, Faker::Internet.email] }
  let(:test_user) { add_new_user(@account, { email: to_emails.first }) }
  let(:dynamic_templates) { double('DynamicNotificationTemplates') }

  describe '#deliver_requester_notification template_metadata branches' do
    let(:notif) do
      double('EmailNotification',
             dynamic_notification_templates: dynamic_templates,
             get_requester_template: ['', ''],
             get_requester_plain_template: '',
             notification_type: 1,
             cc_notification?: false)
    end

    before do
      test_ticket.update(responder: test_user)
      allow(dynamic_templates).to receive(:requester_template).and_return(dynamic_templates)
      allow(dynamic_templates).to receive(:active).and_return(dynamic_templates)
      allow(dynamic_templates).to receive(:for_language).with(test_ticket.requester.language).and_return(true)
    end

    it 'fetches multi-portal placeholder metadata when multiple_portals_itsm_enabled? is true' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)

      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original
      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        test_ticket.requester,
        hash_including(
          resolution_type: :requester,
          requester: test_ticket.requester,
          workspace: test_ticket.workspace,
          entity: test_ticket
        )
      ).and_return({})

      described_class.deliver_requester_notification(test_ticket.requester, [], notif, test_ticket, nil, to_emails.first)
      expect(mock_smtp.delivered_mails).not_to be_empty
    ensure
      mock_smtp&.clear_mails
    end

    it 'returns empty template metadata when multiple_portals_itsm_enabled? is false' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)

      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original
      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

      described_class.deliver_requester_notification(test_ticket.requester, [], notif, test_ticket, nil, to_emails.first)
      expect(mock_smtp.delivered_mails).not_to be_empty
    ensure
      mock_smtp&.clear_mails
    end
  end

  describe '.notify_approval_process template_metadata branches' do
    include Itil::ApprovalHelper

    let(:approval_ticket) { create_ticket(ticket_type: 'Service Request', cc_emails: ['cc@example.com']) }
    let(:approval_user) { add_new_user(@account, { email: Faker::Internet.email }) }
    let(:status_approval) { create_service_request_approval(approvable: approval_ticket, status: 1) }

    before do
      @account.email_notifications.find_or_create_by(
        notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
        workspace_id: approval_ticket.workspace_id
      ) do |n|
        n.requester_notification = true
        n.agent_notification = true
        n.requester_template = '<p>{{ticket.subject}}</p>'
        n.requester_subject_template = 'Approval - {{ticket.subject}}'
      end
    end

    it 'fetches multi-portal template metadata when multiple_portals_itsm_enabled? is true' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)

      e_notification = @account.email_notifications.find_by(
        notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
        workspace_id: approval_ticket.workspace_id
      )

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(
          resolution_type: :requester,
          requester: approval_ticket.requester,
          workspace: approval_ticket.workspace,
          entity: approval_ticket
        )
      ).and_return({})

      described_class.notify_approval_process(approval_user, e_notification, approval_ticket, [approval_user.email], status_approval)
    ensure
      mock_smtp&.clear_mails
    end

    it 'uses empty template metadata when multiple_portals_itsm_enabled? is false' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)

      e_notification = @account.email_notifications.find_by(
        notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
        workspace_id: approval_ticket.workspace_id
      )

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
        'resolve_template_metadata', nil, hash_including(resolution_type: :requester)
      )

      described_class.notify_approval_process(approval_user, e_notification, approval_ticket, [approval_user.email], status_approval)
    ensure
      mock_smtp&.clear_mails
    end
  end

  describe '.resolve_ticket_cc_template_metadata' do
    it 'returns empty hash when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)

      result = described_class.resolve_ticket_cc_template_metadata(double('ticket'))
      expect(result).to eq({})
    end

    it 'returns empty hash when multiple_portals_itsm_enabled? is false' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      result = described_class.resolve_ticket_cc_template_metadata(test_ticket)
      expect(result).to eq({})
    end

    it 'fetches requester template metadata when multiple_portals_itsm_enabled? is true' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(
          resolution_type: :requester,
          requester: test_ticket.requester,
          workspace: test_ticket.workspace,
          entity: test_ticket
        )
      ).and_return({ registers: { recipient_host: 'portal.example.com' } })

      result = described_class.resolve_ticket_cc_template_metadata(test_ticket)
      expect(result).to eq({ registers: { recipient_host: 'portal.example.com' } })
    end
  end
end
