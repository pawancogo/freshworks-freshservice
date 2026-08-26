# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::SuggestAgentController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ::Ticket::TicketsTestHelper

  let(:ticket) { create_ticket }
  let(:response_data) { { agent_id: 21, rease_time: '2025-08-04 10:00:00' } }

  before do
    allow(controller).to receive(:current_user).and_return(@agent)
    allow(controller).to receive(:current_account).and_return(@account)
    allow_any_instance_of(Ticket::AgentSuggestionService).to receive(:call).and_return(response_data)
    allow(controller).to receive(:api_current_user).and_return(@agent)
  end

  describe 'GET #suggest' do
    context 'when item is loaded successfully' do
      before do
        allow(controller).to receive(:load_object).and_return(true)
        controller.instance_variable_set(:@item, ticket)
      end

      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      it 'returns a successful response' do
        get :suggest, construct_params({ id: ticket.display_id, version: 'private' })
        expect(response).to be_successful
      end

      it 'calls the service and assigns response data' do
        get :suggest, construct_params({ id: ticket.display_id, version: 'private' })
        expect(controller.instance_variable_get(:@response_data)).to eq(response_data)
      end

    end

  end
end
