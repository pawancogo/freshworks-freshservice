# frozen_string_literal: true

require 'spec_helper'
RSpec.describe PostIncidentReportNotifier, type: :mailer do
  include TicketHelper

  describe 'portal resolution for PIR_SHARED' do
    let(:resolved_portal) { double('Portal', host: 'pir-portal.example.com', url_protocol: 'https') }
    let(:portal_metadata) do
      {
        registers: {
          recipient_host: resolved_portal.host,
          resolved_portal: resolved_portal,
          host_protocol: resolved_portal.url_protocol
        }
      }
    end

    let(:ticket) { create_ticket }
    let(:pir) { double('PostIncidentReport', id: 1, ticket: ticket, workspace: ticket.workspace, to_liquid: {}, blank?: false) }
    let(:user_performed) { add_new_user(@account, skip_user_activation_email: true) }
    let(:sharer_user) { add_new_user(@account, skip_user_activation_email: true) }
    let(:e_notification) do
      double('EmailNotification',
             notification_type: Itil::EmailNotificationConstants::PIR_SHARED,
             requester_notification?: true,
             get_requester_template: ['PIR subject', '<p>PIR body</p>'],
             get_requester_plain_template: 'PIR plain body')
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
      allow_any_instance_of(User).to receive(:create_freshid_v2_user).and_return(true)
      allow(MobileFooterUrlEmailNotifications).to receive(:construct_mobile_url).and_return({})
      allow(Helpdesk::TicketNotifier).to receive(:email_notification).and_return(double(deliver_custom: true))
    end

    context 'when multi-portal ITSM is enabled' do
      before { allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'resolves portal with :requester resolution using pir.ticket for PIR_SHARED' do
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          nil,
          resolution_type: :requester,
          requester: pir.ticket.requester,
          workspace: pir.ticket.workspace,
          source_portal: pir.ticket.try(:source_portal),
          entity: pir.ticket
        ).and_return(portal_metadata)

        notifier = described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification, email_content: nil)
        notifier.deliver_pir_requester_notification(sharer_user, [sharer_user.email], [sharer_user.email])
      end
    end

    context 'when Account.current is nil' do
      it 'does not resolve portal for PIR_SHARED' do
        # Force all lazy lets that need Account.current (add_new_user, create_ticket)
        # to evaluate before Account.current is stubbed to nil.
        sharer    = sharer_user
        performer = user_performed
        the_pir   = pir # triggers ticket + pir let evaluation

        allow(Account).to receive(:current).and_return(nil)

        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
          'resolve_template_metadata', anything, hash_including(resolution_type: :requester)
        )

        notifier = described_class.new(pir: the_pir, user_performed: performer, e_notification: e_notification, email_content: nil)
        notifier.deliver_pir_requester_notification(sharer, [sharer.email], [sharer.email])
      end
    end

    context 'when multi-portal ITSM is disabled' do
      before { allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'does not resolve portal for PIR_SHARED' do
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
          'resolve_template_metadata', anything, hash_including(resolution_type: :requester)
        )

        notifier = described_class.new(pir: pir, user_performed: user_performed, e_notification: e_notification, email_content: nil)
        notifier.deliver_pir_requester_notification(sharer_user, [sharer_user.email], [sharer_user.email])
      end
    end

    context 'when multi-portal ITSM is enabled but pir.ticket is blank' do
      let(:pir_without_ticket) { double('PostIncidentReport', id: 2, ticket: nil, workspace: nil, to_liquid: {}, blank?: false) }

      before { allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'returns empty template metadata when pir.ticket is blank' do
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
          'resolve_template_metadata', anything, hash_including(resolution_type: :requester)
        )

        notifier = described_class.new(pir: pir_without_ticket, user_performed: user_performed, e_notification: e_notification, email_content: nil)
        notifier.deliver_pir_requester_notification(sharer_user, [sharer_user.email], [sharer_user.email])
      end
    end
  end
end
