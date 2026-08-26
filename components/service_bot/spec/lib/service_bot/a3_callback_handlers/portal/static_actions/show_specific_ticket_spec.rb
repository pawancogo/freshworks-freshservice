# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowSpecificTicket, type: :unit do
  include A3StaticActionParamsHelper

  describe '#message_payload' do
    context 'when a specific ticket is present' do
      let(:params) { params_with_specific_ticket_hash(sample_ticket_data, request_status: 'resolved') }
      let(:intent) { described_class.new(params: params) }

      it 'uses card/tickets mime type' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('card/tickets')
      end

      it 'includes a single ticket item from the nested response' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['type']).to eq('ticket')
        expect(content['items'].length).to eq(1)
        expect(content['items'].first['title']).to eq('VPN not working')
      end

      it 'uses the specific ticket summary text' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['summary_text']).to eq(I18n.t('integrations.portal_template.show_specfic_ticket'))
      end
    end

    context 'when no ticket is present' do
      let(:params) { params_with_specific_ticket_hash([], request_status: 'resolved') }
      let(:intent) { described_class.new(params: params) }

      it 'falls back to text/md mime type' do
        payload = intent.send(:message_payload)
        expect(payload[:mime_type]).to eq('text/md')
      end

      it 'uses the ticket-not-found message' do
        payload = intent.send(:message_payload)
        content = JSON.parse(payload[:content])

        expect(content['summary_text']).to eq(I18n.t('answer_bot.ticket_not_found'))
        expect(content['type']).to eq('message')
      end
    end
  end
end
