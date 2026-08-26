# frozen_string_literal: true
require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket
  module Suggest
    RSpec.describe InitiatingChangesController, type: :controller, v2_controller: true do
      routes { Ticket::Engine.routes }
      include TicketHelper
      include Itil::ChangeHelper
      include ControllerTestHelper
      include JsonPattern
      include StateFlowHelper

      let(:ticket) { create_ticket }
      let(:change) { create_change(status: Itil::Change::CLOSED) }
      let(:requester_include) { 'requester' }

      before do
        setup
        stub_private_api
        set_state_flow_status
        allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets view_changes initiating_change_suggester))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        agent.make_current
      end

      # /api/_/tickets/:id/suggest/initiating-change
      describe 'GET #index' do
        let(:closed_changes) do
          3.times.map do
            create_change(status: Itil::Change::CLOSED)
          end
        end

        let(:open_changes) do
          2.times.map do
            create_change(status: Itil::Change::OPEN)
          end
        end

        let(:ml_response) do
          {
            'initiating-changes' => (closed_changes + open_changes).map do |change|
              {
                'change_id' => change.id,
                'score' => Faker::Number.between(from: 0.01, to: 1.0)
              }
            end
          }
        end

        context 'when valid params are passed' do
          it 'returns the closed change ids' do
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:success)
            expect(parsed_response['initiating_changes']['closed']).to match_array(closed_changes.map(&:display_id))
          end

          it 'returns the empty change ids' do
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { 'initiating_changes' => [] }, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:success)
            expect(parsed_response['initiating_changes']['closed']).to be_empty
          end
        end

        context 'when freddy is returns bad request' do
          it 'renders no content' do
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: {}, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when agent does not have the initiating_change_suggester privilege' do
          it 'returns forbidden' do
            role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets))
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
            login_as(agent)
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket doesnt exist' do
          it 'renders not found' do
            get(:index, params: controller_params(id: Faker::Number.number)[:params])
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when itom_incident_rca flag is not enabled' do
          before do
            allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          end

          it 'renders success' do
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:success)
          end
        end

        context 'when freddy copilot feature is not enabled' do
          before do
            allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(false)
          end

          it 'renders error' do
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:forbidden)
            match_json(request_error_pattern(:require_feature, feature: 'freddy_copilot'))
          end
        end

        context 'when ticket type validation' do
          context 'when ticket type is Incident' do
            it 'allows access and returns success' do
              incident_ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
              allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response, response_headers: {'x-request-id' => '123'}))
              get(:index, params: controller_params(id: incident_ticket.display_id)[:params])
              expect(response).to have_http_status(:success)
            end
          end

          context 'when ticket type is Major Incident' do
            it 'allows access and returns success' do
              @account.features.major_incident.create if @account.features.major_incident.blank?
              Current::MajorIncident.mim_event!

              major_incident_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
              allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response, response_headers: {'x-request-id' => '123'}))
              get(:index, params: controller_params(id: major_incident_ticket.display_id)[:params])
              expect(response).to have_http_status(:success)
            ensure
              RequestStore[:mim_event] = nil
            end
          end

          context 'when ticket type is Service Request' do
            it 'returns bad request' do
              service_request_ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
              get(:index, params: controller_params(id: service_request_ticket.display_id)[:params])
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['message']).to eq(I18n.t('helpdesk.flash.invalid_ticket_type'))
            end
          end
        end

        context 'when caching initiating change suggestions' do
          it 'caches only closed changes, not open changes when mee_sts_improvements is enabled' do
            open_change = create_change(status: Itil::Change::OPEN)
            ml_response_with_open = {
              'initiating-changes' => (closed_changes + [open_change]).map do |change|
                {
                  'change_id' => change.id,
                  'score' => Faker::Number.between(from: 0.01, to: 1.0)
                }
              end
            }
            Account.current.enable_mee_sts_improvements!
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response_with_open, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:success)
            expect(parsed_response['initiating_changes']['closed']).to match_array(closed_changes.map(&:display_id))
            expect(parsed_response['initiating_changes']['closed']).not_to include(open_change.display_id)
            cached_closed_change_ids = Ticket::SuggestInitiatingClosedChange.new(ticket: ticket).cached_closed_change_ids
            expect(cached_closed_change_ids).to eq(parsed_response['initiating_changes']['closed'])
          end

          it 'does not cache closed changes when mee_sts_improvements is disabled' do
            open_change = create_change(status: Itil::Change::OPEN)
            ml_response_with_open = {
              'initiating-changes' => (closed_changes + [open_change]).map do |change|
                {
                  'change_id' => change.id,
                  'score' => Faker::Number.between(from: 0.01, to: 1.0)
                }
              end
            }
            Account.current.clear_mee_sts_improvements!
            allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: ml_response_with_open, response_headers: {'x-request-id' => '123'}))
            get(:index, params: controller_params(id: ticket.display_id)[:params])
            expect(response).to have_http_status(:success)
            expect(parsed_response['initiating_changes']['closed']).to match_array(closed_changes.map(&:display_id))
            expect(parsed_response['initiating_changes']['closed']).not_to include(open_change.display_id)
            cached_closed_change_ids = Ticket::SuggestInitiatingClosedChange.new(ticket: ticket).cached_closed_change_ids
            expect(cached_closed_change_ids).to eq([])
          end
        end
      end

      # /api/_/tickets/:id/suggest/initiating-change/preview?ids=18,44,33,16,48&include=requester
      describe 'GET #preview' do
        context 'when itom_incident_rca flag is enabled' do
          context 'when valid params are passed' do
            it 'renders the preview with requester' do
              get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id, include: requester_include)[:params])
              expect(response).to have_http_status(:success)
              expect(parsed_response.dig('changes', 0, 'id')).to eq(change.display_id)
              expect(parsed_response.dig('changes', 0, 'requester')).to be_present
            end

            it 'renders the preview without requester' do
              get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id)[:params])
              expect(response).to have_http_status(:success)
              expect(parsed_response.dig('changes', 0, 'id')).to eq(change.display_id)
              expect(parsed_response.dig('changes', 0, 'requester')).to be_nil
            end
          end

          context 'when invalid params are passed' do
            it 'renders validation errors for params' do
              get(:preview, params: controller_params(id: ticket.display_id, invaild_params: change.display_id, include: requester_include)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('invaild_params', :invalid_field)])
            end

            it 'returns validation errors for invalid ids params' do
              get(:preview, params: controller_params(id: ticket.display_id, ids: Faker::Number.negative, include: requester_include)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern_with_nested_field('ids', [0], :datatype_mismatch, expected_data_type: 'Positive Integer')])
            end

            it 'returns validation errors for invalid include params' do
              get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id, include: 'invalid')[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('include', :not_included, list: 'requester', code: :invalid_value)])
            end
          end
        end

        context 'when ticket doesnt exist' do
          it 'renders not found' do
            get(:preview, params: controller_params(id: Faker::Number.negative, ids: change.display_id, include: requester_include)[:params])
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when itom_incident_rca flag is not enabled' do
          before do
            allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          end

          it 'renders error' do
            get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id, include: requester_include)[:params])
            expect(response).to have_http_status(:success)
          end
        end

        context 'when freddy copilot feature is not enabled' do
          before do
            allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(false)
          end

          it 'renders error' do
            get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id, include: requester_include)[:params])
            expect(response).to have_http_status(:forbidden)
            match_json(request_error_pattern(:require_feature, feature: 'freddy_copilot'))
          end
        end

        context 'when agent does not have the initiating_change_suggester privilege' do
          it 'returns forbidden' do
            role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets))
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
            login_as(agent)
            get(:preview, params: controller_params(id: ticket.display_id, ids: change.display_id, include: requester_include)[:params])
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when ticket type validation' do
          context 'when ticket type is Incident' do
            it 'allows access and returns success' do
              incident_ticket = create_ticket(ticket_type: TicketConstants::INCIDENT)
              get(:preview, params: controller_params(id: incident_ticket.display_id, ids: change.display_id, include: requester_include)[:params])
              expect(response).to have_http_status(:success)
            end
          end

          context 'when ticket type is Major Incident' do
            it 'allows access and returns success' do
              @account.features.major_incident.create if @account.features.major_incident.blank?
              Current::MajorIncident.mim_event!

              major_incident_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
              get(:preview, params: controller_params(id: major_incident_ticket.display_id, ids: change.display_id, include: requester_include)[:params])
              expect(response).to have_http_status(:success)
            ensure
              RequestStore[:mim_event] = nil
            end
          end

          context 'when ticket type is Service Request' do
            it 'returns bad request' do
              service_request_ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
              get(:preview, params: controller_params(id: service_request_ticket.display_id, ids: change.display_id, include: requester_include)[:params])
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['message']).to eq(I18n.t('helpdesk.flash.invalid_ticket_type'))
            end
          end
        end
      end

      private

      def set_state_flow_status(status: :inactive)
        @account.stateflows.each do |stateflow|
          stateflow.status = StateMachine::StateFlow::STATES[status]
          stateflow.save!
        end
      end
    end
  end
end
