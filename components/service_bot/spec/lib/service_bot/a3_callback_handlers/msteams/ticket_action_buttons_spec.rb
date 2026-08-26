# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::TicketActionButtons, type: :unit do
  include A3StaticActionParamsHelper
  include TicketHelper

  let(:host_class) do
    Class.new(ServiceBot::A3CallbackHandlers::BaseIntent) do
      include ServiceBot::A3CallbackHandlers::Msteams::TicketActionButtons

      def call
        nil
      end
    end
  end

  def host_with_annotation(request_body:, message_source_type: 'SHOW_MY_TICKETS')
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: request_body },
      response: { body: '{}' }
    }
    params = static_action_base_params(
      message_source_type: message_source_type,
      action_annotations: [annotation]
    )
    host_class.new(params: params)
  end

  before do
    @account.make_current
    @agent.make_current
  end

  describe '#annotation_request_ticket_type' do
    it 'reads ticket_type from the system action annotation request body' do
      host = host_with_annotation(request_body: { ticket_type: 'requested' }.to_json)

      expect(host.send(:annotation_request_ticket_type)).to eq('requested')
    end

    it 'returns nil when the request body does not parse to a Hash' do
      host = host_with_annotation(request_body: '[]')

      expect(host.send(:annotation_request_ticket_type)).to be_nil
    end

    it 'returns nil when system_action_annotation has no request body' do
      params = static_action_base_params(action_annotations: [])
      host = host_class.new(params: params)

      expect(host.send(:annotation_request_ticket_type)).to be_nil
    end
  end

  describe '#helpdesk_ticket_for_display_id' do
    it 'returns nil when display_id is blank' do
      host = host_with_annotation(request_body: '{}')

      expect(host.send(:helpdesk_ticket_for_display_id, nil)).to be_nil
      expect(host.send(:helpdesk_ticket_for_display_id, '')).to be_nil
    end

    it 'finds the helpdesk ticket by display_id' do
      helpdesk_ticket = create_ticket(requester_id: User.current.id)
      host = host_with_annotation(request_body: '{}')

      expect(host.send(:helpdesk_ticket_for_display_id, helpdesk_ticket.display_id)).to eq(helpdesk_ticket)
    end
  end

  describe '#helpdesk_tickets_by_display_id' do
    it 'returns an empty hash when ticket rows have no ids' do
      host = host_with_annotation(request_body: '{}')

      expect(host.send(:helpdesk_tickets_by_display_id, [{ subject: 'No id' }])).to eq({})
      expect(host.send(:helpdesk_tickets_by_display_id, [])).to eq({})
    end

    it 'indexes helpdesk tickets by display_id for annotation ticket rows' do
      helpdesk_ticket = create_ticket(requester_id: User.current.id)
      host = host_with_annotation(request_body: '{}')
      tickets_list = [
        { id: helpdesk_ticket.display_id, human_display_id: helpdesk_ticket.human_display_id }
      ]

      result = host.send(:helpdesk_tickets_by_display_id, tickets_list)

      expect(result.keys).to eq([helpdesk_ticket.display_id])
      expect(result[helpdesk_ticket.display_id]).to eq(helpdesk_ticket)
    end
  end

  describe '#action_buttons_enabled?' do
    it 'is true for SHOW_SPECIFIC_TICKET regardless of ticket_type in request' do
      host = host_with_annotation(
        request_body: { ticket_id: '5' }.to_json,
        message_source_type: 'SHOW_SPECIFIC_TICKET'
      )

      expect(host.send(:action_buttons_enabled?)).to be(true)
    end

    it 'is true for SHOW_MY_TICKETS only when ticket_type is requested' do
      host = host_with_annotation(request_body: { ticket_type: 'requested' }.to_json)

      expect(host.send(:action_buttons_enabled?)).to be(true)
    end

    it 'is false for SHOW_MY_TICKETS when ticket_type is assigned' do
      host = host_with_annotation(request_body: { ticket_type: 'assigned' }.to_json)

      expect(host.send(:action_buttons_enabled?)).to be(false)
    end
  end
end
