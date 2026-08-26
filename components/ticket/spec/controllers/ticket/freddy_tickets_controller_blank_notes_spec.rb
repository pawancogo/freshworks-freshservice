# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::FreddyTicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ControllerTestHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper

  before { setup }

  context 'Ticket reply follow_up' do
    it 'Should return 202 and not send blank note bodies to ML API when ticket has empty notes from workflow automation' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      create_note(user_id: @agent.id, ticket_id: test_tkt.id, source: 2, body: '')
      create_note(user_id: @agent.id, ticket_id: test_tkt.id, source: 2, body: 'Valid conversation content')
      ml_request_body = nil
      allow_any_instance_of(MlServiceProxy).to receive(:call) do |proxy|
        ml_request_body = proxy.instance_variable_get(:@body)
        Faraday::Response.new(status: 202, body: {})
      end
      post :reply_suggestion, construct_params({id: test_tkt.display_id, target_lang: 'en', intent: 'more_info', version: 'private'})
      expect(response.status).to be(202)
      expect(ml_request_body[:conversations].map { |c| c[:body] }).to all(be_present) if ml_request_body&.key?(:conversations)
    ensure
      stub_public_api
    end
  end
end
