# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe Helpdesk::Note, type: :helper do
  include ItilWebhook::WebhooksSpecHelper
  include TicketHelper
  include NoteTestHelper

  before do
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    @webhook_temp_create = create_test_webhook(:note_create, :ticket)
  end

  describe 'Ticket webhook' do

    it 'should trigger create note event in ticket' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      ticket = create_ticket
      note = create_note(ticket_id: ticket.id)
      perform_bulk_params = {
        parent_cls_name: ticket.class.name,
        parent_id: note.get_parent_id,
        cls_name: note.class.name,
        id: note.id,
        payload_type: 'note_create',
        payload_subtype: 'ticket',
        event_full_type: 'note_create##ticket'
      }
      webhook_pusher = ItilWebhook::PushToCentral.new
      webhook_pusher.perform_bulk(perform_bulk_params)
      refute_nil webhook_pusher.instance_variable_get('@payload')
    end
  end
end
