# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper

  describe '#portal_host' do
    let(:ticket) { create_ticket }

    before do
      allow(Account).to receive(:current).and_return(Account.current)
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'returns portal.portal_url when it is present' do
        allow(ticket).to receive(:portal).and_return(double('Portal', portal_url: 'https://portal.example.com'))

        expect(ticket.portal_host).to eq('https://portal.example.com')
      end

      it 'falls back to Account.current.full_domain when portal.portal_url is blank' do
        allow(ticket).to receive(:portal).and_return(double('Portal', portal_url: nil))
        allow(Account.current).to receive(:full_domain).and_return('myaccount.freshservice.com')

        expect(ticket.portal_host).to eq('myaccount.freshservice.com')
      end
    end

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      context 'when request_host is present' do
        it 'returns request_host immediately' do
          expect(ticket.portal_host('custom-host.example.com')).to eq('custom-host.example.com')
        end

        it 'does not call Email::PortalResolver.resolve' do
          expect(::Email::PortalResolver).not_to receive(:resolve)

          ticket.portal_host('custom-host.example.com')
        end
      end

      context 'when request_host is blank and Email::PortalResolver resolves a portal' do
        let(:workspace)        { double('Workspace') }
        let(:workspace_portal) { double('Portal', host: 'workspace-portal.example.com') }

        before do
          allow(ticket).to receive(:workspace).and_return(workspace)
          allow(::Email::PortalResolver).to receive(:resolve).with(
            resolution_type: :workspace,
            workspace: workspace
          ).and_return(workspace_portal)
        end

        it 'returns workspace_based_portal.host' do
          expect(ticket.portal_host).to eq('workspace-portal.example.com')
        end

        it 'calls Email::PortalResolver.resolve with resolution_type: :workspace and the ticket workspace' do
          ticket.portal_host

          expect(::Email::PortalResolver).to have_received(:resolve).with(
            resolution_type: :workspace,
            workspace: workspace
          )
        end
      end

      context 'when request_host is blank and Email::PortalResolver returns nil' do
        before do
          allow(ticket).to receive(:workspace).and_return(double('Workspace'))
          allow(::Email::PortalResolver).to receive(:resolve).and_return(nil)
        end

        it 'falls back to portal.portal_url when present' do
          allow(ticket).to receive(:portal).and_return(double('Portal', portal_url: 'https://fallback.example.com'))

          expect(ticket.portal_host).to eq('https://fallback.example.com')
        end

        it 'falls back to Account.current.full_domain when portal.portal_url is blank' do
          allow(ticket).to receive(:portal).and_return(double('Portal', portal_url: nil))
          allow(Account.current).to receive(:full_domain).and_return('myaccount.freshservice.com')

          expect(ticket.portal_host).to eq('myaccount.freshservice.com')
        end
      end
    end
  end
end
