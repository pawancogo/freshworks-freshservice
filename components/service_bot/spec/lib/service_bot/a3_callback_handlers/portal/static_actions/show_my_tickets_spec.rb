# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyTickets, type: :unit do
  include A3StaticActionParamsHelper

  describe '#call' do
    it 'posts message to RTS' do
      params = params_with_tickets([sample_ticket_data])

      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: params).call
    end

    it 'posts message to RTS when no tickets' do
      params = params_without_tickets

      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: params).call
    end
  end

  describe '#message_payload' do
    context 'when tickets are present' do
      let(:params) { params_with_tickets([sample_ticket_data], request_status: 'open') }
      let(:intent) { described_class.new(params: params) }

      it 'has mime_type card/tickets' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('card/tickets')
      end

      it 'includes ticket items in content' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['type']).to eq('ticket')
        expect(content['items'].length).to eq(1)
        expect(content['items'].first['title']).to eq('VPN not working')
      end

      it 'includes action_buttons in metadata actions' do
        payload = intent.send(:message_payload)
        actions = payload[:metadata][:actions]

        expect(actions.length).to eq(1)
        expect(actions.first[:id]).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS')
        expect(actions.first[:type]).to eq('button')
      end

      it 'includes summary_text from tickets_found_text' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['summary_text']).to eq(I18n.t('integrations.portal_template.tickets_show_generic', status: 'open'))
      end
    end

    context 'when no tickets' do
      let(:params) { params_without_tickets }
      let(:intent) { described_class.new(params: params) }

      it 'has mime_type text/md' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('text/md')
      end

      it 'includes no_tickets summary_text' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['summary_text']).to eq(I18n.t('integrations.portal_template.no_ticket_to_list'))
        expect(content['type']).to eq('message')
        expect(content['items']).to eq([])
      end

      it 'does not include actions in metadata' do
        payload = intent.send(:message_payload)
        expect(payload[:metadata]).not_to have_key(:actions)
      end
    end
  end

  describe '#tickets_found_text' do
    it 'returns the localized generic tickets message with status' do
      params = params_with_tickets([sample_ticket_data], request_status: 'open')
      intent = described_class.new(params: params)

      text = intent.send(:tickets_found_text)
      expected = I18n.t('integrations.portal_template.tickets_show_generic', status: 'open')

      expect(text).to eq(expected)
    end

    it 'converts nil request_status to empty string' do
      params = params_with_tickets([sample_ticket_data])
      intent = described_class.new(params: params)
      allow(intent).to receive(:request_status).and_return(nil)

      text = intent.send(:tickets_found_text)
      expected = I18n.t('integrations.portal_template.tickets_show_generic', status: '')

      expect(text).to eq(expected)
    end
  end

  describe '#no_tickets_text' do
    it 'returns the localized no tickets message' do
      params = params_without_tickets
      intent = described_class.new(params: params)

      expect(intent.send(:no_tickets_text)).to eq(I18n.t('integrations.portal_template.no_ticket_to_list'))
    end
  end

  describe '#action_buttons' do
    it 'returns the all-tickets button' do
      params = params_with_tickets([sample_ticket_data])
      intent = described_class.new(params: params)

      buttons = intent.send(:action_buttons)

      expect(buttons.length).to eq(1)
      expect(buttons.first).to eq(
        id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS',
        type: 'button',
        text: I18n.t('integrations.portal_template.all_tickets'),
        data: {}
      )
    end
  end

  describe 'end-to-end payload structure' do
    let(:tickets) { [sample_ticket_data, sample_ticket_data(id: 200, subject: 'Email issue')] }
    let(:params) { params_with_tickets(tickets, request_status: 'pending') }
    let(:intent) { described_class.new(params: params) }

    it 'builds a complete valid RTS payload with multiple tickets' do
      payload = intent.send(:message_payload)

      expect(payload[:mime_type]).to eq('card/tickets')
      expect(payload[:message_id]).to eq('req-456')

      content = JSON.parse(payload[:content])
      expect(content['items'].length).to eq(2)
      expect(content['items'].map { |i| i['id'] }).to contain_exactly(101, 200)

      meta = payload[:metadata]
      expect(meta[:trace_id]).to eq('req-456')
      expect(meta[:conversation_id]).to eq('conv-123')
      expect(meta[:actions].length).to eq(1)
      expect(meta[:annotations].length).to eq(1)
    end
  end
end
