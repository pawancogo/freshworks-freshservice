# frozen_string_literal: true

require 'spec_helper'

module Ticket
  RSpec.describe JourneyRequestsController, type: :controller do
    include ::BusinessRules::Constants
    include Import::CustomField
    include ::Ticket::TicketFieldsTestHelper
    include BusinessRulesHelper
    include TicketHelper
    include ContactFieldsHelper
    include RolesHelper

    before do
      setup
      @agent.make_current
      allow_any_instance_of(Ticket::ApplicationController).to receive(:current_user).and_return(@agent)
    end

    routes { Ticket::Engine.routes }

    let(:ticket) { create_ticket }
    let(:journey_data) { { id: 1, name: 'Test Journey', status: 'active' } }

    describe '#index' do
      before do
        allow(controller).to receive(:load_ticket).and_return(true)
        allow(controller).to receive(:verify_permission).and_return(true)
        allow(controller).to receive(:validate_filter_params).and_return(true)
        allow(controller).to receive(:ensure_feature_enabled).and_return(true)

        allow(controller).to receive(:get_journey_request_data).and_return(journey_data)
        allow(controller).to receive(:render_journey_request_blueprint).and_return([])
        allow(controller).to receive(:render_user_data).and_return({})

        controller.instance_variable_set(:@ticket, ticket)

        allow(controller).to receive(:load_object).and_return(true)
        allow(controller).to receive(:check_privilege).and_return(true)
      end

      context 'when journeys feature is enabled' do
        context 'when journey data exists' do
          it 'renders success response with journey data' do
            allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
            allow(controller).to receive(:get_journey_request_data).and_return(journey_data)
            get :index, params: { ticket_id: ticket.display_id, format: :json }
            response_data = JSON.parse(response.body)
            expect(response_data).to have_key('journey_requests')
            expect(response_data).to have_key('user')
          end

          it 'calls get_journey_request_data with ticket' do
            allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
            expect(controller).to receive(:get_journey_request_data).with(ticket).and_return(journey_data)
            allow(controller).to receive(:render_journey_request_blueprint).and_return([])
            allow(controller).to receive(:render_user_data).and_return({})
            get :index, params: { ticket_id: ticket.display_id , format: :json}
          end

          it 'calls render_journey_request_blueprint with journey data' do
            allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
            expect(controller).to receive(:render_journey_request_blueprint).with(journey_data).and_return([])
            allow(controller).to receive(:render_user_data).and_return({})
            get :index, params: { ticket_id: ticket.display_id , format: :json}
          end

          it 'calls render_user_data with journey data' do
            allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
            expect(controller).to receive(:render_user_data).with(journey_data).and_return({})
            allow(controller).to receive(:render_journey_request_blueprint).and_return([])
            get :index, params: { ticket_id: ticket.display_id , format: :json}
          end
        end

        context 'when journey data does not exist' do

          it 'renders not found response' do
            allow(controller).to receive(:get_journey_request_data).and_return(nil)
            get :index, params: { ticket_id: ticket.display_id, format: :json}

            expect(response).to have_http_status(:not_found)
            response_data = JSON.parse(response.body)
            expect(response_data['journey_requests']).to eq([])
            expect(response_data['user']).to eq({})
          end
        end
      end
    end

    describe '#ensure_feature_enabled (before_action)' do
      before do
        allow(controller).to receive(:load_ticket).and_return(true)
        allow(controller).to receive(:verify_permission).and_return(true)
        allow(controller).to receive(:validate_filter_params).and_return(true)
        allow(controller).to receive(:load_object).and_return(true)
        allow(controller).to receive(:check_privilege).and_return(true)
        controller.instance_variable_set(:@ticket, ticket)
      end

      context 'when feature is enabled' do

        it 'allows the action to proceed' do
          allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
          allow(controller).to receive(:get_journey_request_data).and_return(journey_data)
          allow(controller).to receive(:render_journey_request_blueprint).and_return([])
          allow(controller).to receive(:render_user_data).and_return({})
          get :index, params: { ticket_id: ticket.display_id , format: :json}
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe '#validate_filter_params (before_action)' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(controller).to receive(:load_ticket).and_return(true)
        allow(controller).to receive(:verify_permission).and_return(true)
        allow(controller).to receive(:ensure_feature_enabled).and_return(true)
        allow(controller).to receive(:load_object).and_return(true)
        allow(controller).to receive(:check_privilege).and_return(true)
        controller.instance_variable_set(:@ticket, ticket)
      end

      it 'calls super with TICKET_ID constant' do
        expect(controller).to receive(:validate_filter_params).and_call_original

        allow(controller).to receive(:get_journey_request_data).and_return(journey_data)
        allow(controller).to receive(:render_journey_request_blueprint).and_return([])
        allow(controller).to receive(:render_user_data).and_return({})

        get :index, params: { ticket_id: ticket.display_id, format: :json }
      end
    end

    describe '#user_privilege' do
      it 'returns :view_tickets' do
        expect(controller.send(:user_privilege)).to eq(:view_tickets)
      end
    end

    describe 'included modules and concerns' do
      it 'includes DefaultLocaleConcern' do
        expect(controller.class.included_modules).to include(DefaultLocaleConcern)
      end

      it 'includes Ticket::ItilCommonMethods' do
        expect(controller.class.included_modules).to include(Ticket::ItilCommonMethods)
      end

      it 'includes Ticket::AssociationCommonMethods' do
        expect(controller.class.included_modules).to include(Ticket::AssociationCommonMethods)
      end

      it 'includes Journeys::RequestAssociationConcern' do
        expect(controller.class.included_modules).to include(::Journeys::RequestAssociationConcern)
      end
    end

    describe 'business agent check_privilege (ABILITIES)' do
      it 'exposes ticket/journey_request#index to business agents so fetch_privileges is non-empty' do
        resource_key = :'ticket/journey_request'
        expect(ABILITIES).to have_key(resource_key)

        index_abilities = ABILITIES[resource_key].select { |a| a.action == :index }
        expect(index_abilities).not_to be_empty

        business_agent_index = index_abilities.find(&:business_agent)
        expect(business_agent_index).to be_present
        expect(business_agent_index.name).to eq(:manage_tickets)
      end
    end
  end
end
