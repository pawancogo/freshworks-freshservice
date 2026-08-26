# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe A3StaticActionParamsHelper, type: :unit do
  include A3StaticActionParamsHelper

  describe '#static_action_base_params' do
    it 'returns indifferent-access params with default structure' do
      params = static_action_base_params

      expect(params[:product_ticket_id]).to eq('conv-123')
      expect(params[:product_user_id]).to eq('user-1')
      expect(params.dig(:intent_params, :messages)).to be_an(Array)
      expect(params.dig(:metadata, :channel_context, :channel_type)).to eq('support_portal')
    end

    it 'accepts message_source_type override' do
      params = static_action_base_params(message_source_type: 'SHOW_MY_TICKET')

      expect(params.dig(:intent_params, :messages, 0, :message_source_type)).to eq('SHOW_MY_TICKET')
    end

    it 'accepts action_annotations override' do
      annotation = { meta: { id: 'custom' } }
      params = static_action_base_params(action_annotations: [annotation])

      expect(params.dig(:intent_params, :messages, 0, :action_annotations)).to eq([annotation.deep_stringify_keys])
    end

    it 'accepts message_content override' do
      params = static_action_base_params(message_content: 'Custom content')

      expect(params.dig(:intent_params, :messages, 0, :message_content, :content)).to eq('Custom content')
    end
  end

  describe '#sample_ticket_data' do
    it 'returns default ticket structure' do
      data = sample_ticket_data

      expect(data[:id]).to eq(101)
      expect(data[:human_display_id]).to eq('#SR-101')
      expect(data[:subject]).to eq('VPN not working')
      expect(data[:ticket_type]).to eq('Incident')
    end

    it 'merges overrides into default data' do
      data = sample_ticket_data(id: 999, subject: 'Custom subject')

      expect(data[:id]).to eq(999)
      expect(data[:subject]).to eq('Custom subject')
      expect(data[:ticket_type]).to eq('Incident') # unchanged
    end
  end

  describe '#system_action_annotation_with_tickets' do
    it 'builds annotation with tickets in response body' do
      tickets = [sample_ticket_data]
      annotation = system_action_annotation_with_tickets(tickets, request_status: 'open')

      expect(annotation.dig(:response, :body)).to eq(tickets)
      expect(annotation.dig(:request, :body, :status)).to eq('open')
      expect(annotation.dig(:meta, :system_action_info, :id)).to eq('action-1')
    end

    it 'accepts request_status override' do
      annotation = system_action_annotation_with_tickets([], request_status: 'closed')

      expect(annotation.dig(:request, :body, :status)).to eq('closed')
    end
  end

  describe '#params_with_tickets' do
    it 'produces params with system action annotation containing tickets' do
      tickets = [sample_ticket_data, sample_ticket_data(id: 102)]
      params = params_with_tickets(tickets)

      expect(params.dig(:intent_params, :messages, 0, :action_annotations).length).to eq(1)
      annotation = params.dig(:intent_params, :messages, 0, :action_annotations).first
      expect(annotation.dig(:response, :body, :output, :result, :tickets)).to eq(tickets.map(&:deep_stringify_keys))
    end

    it 'accepts extra_annotations' do
      extra = [{ meta: { id: 'extra' } }]
      params = params_with_tickets([sample_ticket_data], extra_annotations: extra)

      expect(params.dig(:intent_params, :messages, 0, :action_annotations).length).to eq(2)
    end
  end

  describe '#params_without_tickets' do
    it 'produces params with empty ticket body' do
      params = params_without_tickets

      annotation = params.dig(:intent_params, :messages, 0, :action_annotations).first
      expect(annotation.dig(:response, :body)).to eq([])
    end
  end

  describe '#params_with_no_annotations' do
    it 'produces params with empty action_annotations' do
      params = params_with_no_annotations

      expect(params.dig(:intent_params, :messages, 0, :action_annotations)).to eq([])
    end
  end

  describe '#params_with_nil_annotations' do
    it 'produces params without action_annotations key' do
      params = params_with_nil_annotations

      expect(params.dig(:intent_params, :messages, 0)).not_to have_key(:action_annotations)
    end
  end
end
