# frozen_string_literal: true
require_relative '../../spec_helper'

# Covers the `resolved_host_and_protocol` helper inherited from BaseDrop.
# Exercised through TicketDrop since it's a concrete BaseDrop subclass.
describe ::Ticket::TicketDrop, type: :model do
  include TicketHelper
  include GroupHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
  end

  let!(:test_ticket) { create_ticket({status: 2}, create_group(@account, {name: 'Ticket drop'})) }

  describe '#resolved_host_and_protocol (inherited from BaseDrop)' do
    let(:fallback_host) { 'fallback.example.com' }
    let(:fallback_protocol) { 'http' }
    let(:ticket_drop) { ::Ticket::TicketDrop.new(test_ticket) }
    let(:resolved_portal) { double('Portal', host: 'resolved.example.com', url_protocol: 'https') }

    context 'when multi-portal ITSM is disabled and the account has a single portal' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(test_ticket.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Account.current.portals).to receive(:count).and_return(1)
      end

      it 'returns the provided fallback host and protocol' do
        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when multi-portal ITSM is disabled on both accounts but the account has multiple portals' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(test_ticket.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Account.current.portals).to receive(:count).and_return(2)
      end

      it 'returns the provided fallback host and protocol without invoking the resolver' do
        ticket_drop.instance_variable_set(:@context, nil)
        allow(test_ticket).to receive(:workspace).and_return(nil)

        expect(Email::PortalResolver).not_to receive(:resolve)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
        allow(test_ticket.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      end

      it 'returns the provided fallback host and protocol' do
        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when the drop source is nil' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Account.current.portals).to receive(:count).and_return(1)
        ticket_drop.instance_variable_set(:@source, nil)
      end

      it 'returns the provided fallback host and protocol without touching the source' do
        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when the drop source has no account' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Account.current.portals).to receive(:count).and_return(1)
        allow(test_ticket).to receive(:account).and_return(nil)
      end

      it 'returns the provided fallback host and protocol' do
        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when multi-portal ITSM is enabled but the account has only one portal' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(1)
      end

      it 'returns the provided fallback host and protocol without invoking the resolver' do
        ticket_drop.instance_variable_set(:@context, nil)
        allow(test_ticket).to receive(:workspace).and_return(nil)

        expect(Email::PortalResolver).not_to receive(:resolve)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when multi-portal ITSM is enabled only on the source account but the account has only one portal' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(test_ticket.account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(1)
      end

      it 'returns the provided fallback host and protocol without invoking the resolver' do
        ticket_drop.instance_variable_set(:@context, nil)
        allow(test_ticket).to receive(:workspace).and_return(nil)

        expect(Email::PortalResolver).not_to receive(:resolve)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end

    context 'when multi-portal ITSM is enabled only on the source account' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(test_ticket.account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
      end

      it 'still resolves through Email::PortalResolver instead of returning the fallback' do
        ticket_drop.instance_variable_set(:@context, nil)
        allow(test_ticket).to receive(:workspace).and_return(nil)

        expect(Email::PortalResolver).to receive(:resolve)
          .with(resolution_type: :workspace, workspace: nil)
          .and_return(resolved_portal)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq('resolved.example.com')
        expect(protocol).to eq('https')
      end
    end

    context 'when multi-portal ITSM is enabled' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
      end

      it 'uses the portal from @context.registers without invoking the resolver' do
        ctx = double('LiquidContext', registers: { resolved_portal: resolved_portal })
        ticket_drop.instance_variable_set(:@context, ctx)

        expect(Email::PortalResolver).not_to receive(:resolve)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq('resolved.example.com')
        expect(protocol).to eq('https')
      end

      it 'calls Email::PortalResolver with an explicit workspace when registers have no resolved_portal' do
        ctx = double('LiquidContext', registers: {})
        ticket_drop.instance_variable_set(:@context, ctx)
        workspace = double('Workspace')

        expect(Email::PortalResolver).to receive(:resolve)
          .with(resolution_type: :requester, workspace: workspace)
          .and_return(resolved_portal)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          resolution_type: :requester,
          workspace: workspace,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq('resolved.example.com')
        expect(protocol).to eq('https')
      end

      it 'falls back to the source workspace when no workspace argument is provided' do
        ticket_drop.instance_variable_set(:@context, nil)
        source_workspace = double('Workspace')
        allow(test_ticket).to receive(:workspace).and_return(source_workspace)

        expect(Email::PortalResolver).to receive(:resolve)
          .with(resolution_type: :workspace, workspace: source_workspace)
          .and_return(resolved_portal)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq('resolved.example.com')
        expect(protocol).to eq('https')
      end

      it 'returns the fallback host and protocol when the resolver returns nil' do
        ticket_drop.instance_variable_set(:@context, nil)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        host, protocol = ticket_drop.send(
          :resolved_host_and_protocol,
          fallback_host: fallback_host,
          fallback_protocol: fallback_protocol
        )

        expect(host).to eq(fallback_host)
        expect(protocol).to eq(fallback_protocol)
      end
    end
  end
end
