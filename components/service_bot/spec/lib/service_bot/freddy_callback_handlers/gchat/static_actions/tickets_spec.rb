# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Tickets, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Tickets

      def base_template_params
        { base: true }
      end

      def gchat_context_switch_list_extras
        { context_switch: false }
      end
    end
  end

  let(:instance) { dummy_class.new }

  let(:ticket) do
    double('Helpdesk::Ticket',
      human_display_id: 'INC-42',
      subject: 'VPN not working',
      ticket_status: double(name: 'Open'),
      status_name: 'Open',
      responder: double(name: 'Agent Smith'),
      created_at: Time.zone.parse('2026-03-10 09:00:00'),
      department: double(name: 'IT'))
  end

  let(:user) do
    double('User', name: 'Requester', email: 'req@test.com').tap do |u|
      allow(u).to receive(:first_name).with(strip: true).and_return('Requester')
    end
  end

  let(:tickets_relation) do
    rel = double('TicketsRelation')
    allow(rel).to receive(:exclude_archived_ws).and_return(rel)
    allow(rel).to receive(:visible).and_return(rel)
    allow(rel).to receive(:includes).and_return(rel)
    allow(rel).to receive(:non_onboarding).and_return(rel)
    allow(rel).to receive(:send).and_return(rel)
    allow(rel).to receive(:order).and_return(rel)
    allow(rel).to receive(:limit).and_return([ticket])
    rel
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(user).to receive(:tickets).and_return(tickets_relation)
    allow(ServiceBot::Helpers::Ticket::UrlHelper).to receive(:support_ticket_url).and_return('https://example.com/tickets/42')
  end

  describe 'constants' do
    it 'defines TICKET_CREATED_AT_FORMAT' do
      expect(described_class::TICKET_CREATED_AT_FORMAT).to eq('%a, %d %b, %Y at %I:%M %p')
    end

    it 'defines REQUESTER_LIST_SIZE as 6' do
      expect(described_class::REQUESTER_LIST_SIZE).to eq(6)
    end
  end

  describe '#show_my_tickets_params' do
    it 'returns ticket list for unresolved open tickets' do
      result = instance.show_my_tickets_params
      expect(result[:tickets]).to be_an(Array)
      expect(result[:tickets_count]).to eq(1)
      expect(result[:message]).to be_present
    end
  end

  describe '#show_my_closed_tickets_params' do
    it 'returns ticket list for resolved/closed tickets' do
      result = instance.show_my_closed_tickets_params
      expect(result[:tickets]).to be_an(Array)
      expect(result[:message]).to include(I18n.t('integrations.service_bot.gchat.show_my_closed_tickets_message', count: 1))
    end
  end

  describe '#show_my_pending_tickets_params' do
    it 'returns ticket list for pending tickets' do
      result = instance.show_my_pending_tickets_params
      expect(result[:tickets]).to be_an(Array)
    end
  end

  describe '#show_tickets' do
    context 'when tickets exist' do
      it 'returns tickets_list_params with formatted tickets' do
        result = instance.send(:show_tickets, scope: :unresolved, status: :open)
        expect(result[:tickets].first[:id]).to eq('INC-42')
        expect(result[:tickets].first[:subject]).to eq('VPN not working')
        expect(result[:tickets].first[:status]).to eq('Open')
        expect(result[:tickets].first[:assigned_to]).to eq('Agent Smith')
        expect(result[:tickets].first[:ticket_url]).to eq('https://example.com/tickets/42')
      end
    end

    context 'when no tickets found' do
      before do
        allow(tickets_relation).to receive(:limit).and_return([])
      end

      it 'returns empty tickets template params' do
        result = instance.send(:show_tickets, scope: :unresolved, status: :open)
        expect(result[:message]).to eq(I18n.t('integrations.service_bot.gchat.static_empty_results'))
      end
    end
  end

  describe '#empty_tickets_template_params' do
    it 'sets raise_a_ticket flag and returns empty message' do
      result = instance.send(:empty_tickets_template_params)
      expect(result[:message]).to eq(I18n.t('integrations.service_bot.gchat.static_empty_results'))
      expect(instance.instance_variable_get(:@_gchat_raise_a_ticket_for_empty)).to be true
    end
  end

  describe '#tickets_list_message_text' do
    it 'returns closed tickets message for resolved status' do
      result = instance.send(:tickets_list_message_text, status: :resolved, count: 3)
      expect(result).to eq(I18n.t('integrations.service_bot.gchat.show_my_closed_tickets_message', count: 3))
    end

    it 'returns open tickets message for open status' do
      result = instance.send(:tickets_list_message_text, status: :open, count: 5)
      expect(result).to eq(I18n.t('integrations.service_bot.gchat.show_my_open_tickets_message', count: 5))
    end

    it 'returns open tickets message for pending status' do
      result = instance.send(:tickets_list_message_text, status: :pending, count: 2)
      expect(result).to eq(I18n.t('integrations.service_bot.gchat.show_my_open_tickets_message', count: 2))
    end
  end

  describe '#tickets_list_params' do
    it 'includes message, tickets, tickets_count, and context_switch extras' do
      result = instance.send(:tickets_list_params, tickets_list: [{ id: 1 }], status: :open)
      expect(result[:tickets]).to eq([{ id: 1 }])
      expect(result[:tickets_count]).to eq(1)
      expect(result[:message]).to be_present
      expect(result).to have_key(:context_switch)
    end
  end

  describe '#tickets_for_gchat' do
    it 'formats each ticket into a hash with required keys' do
      result = instance.send(:tickets_for_gchat, :unresolved)
      expect(result.first).to include(:id, :subject, :status, :assigned_to, :created_at, :ticket_url)
    end

    it 'formats created_at using TICKET_CREATED_AT_FORMAT' do
      result = instance.send(:tickets_for_gchat, :unresolved)
      expect(result.first[:created_at]).to match(/Tue, 10 Mar, 2026 at/)
    end

    context 'when responder is nil' do
      before do
        allow(ticket).to receive(:responder).and_return(nil)
      end

      it 'uses None as assigned_to fallback' do
        result = instance.send(:tickets_for_gchat, :unresolved)
        expect(result.first[:assigned_to]).to eq('None')
      end
    end

    context 'when ticket_status is nil' do
      before do
        allow(ticket).to receive(:ticket_status).and_return(nil)
      end

      it 'falls back to status_name' do
        result = instance.send(:tickets_for_gchat, :unresolved)
        expect(result.first[:status]).to eq('Open')
      end
    end
  end
end
