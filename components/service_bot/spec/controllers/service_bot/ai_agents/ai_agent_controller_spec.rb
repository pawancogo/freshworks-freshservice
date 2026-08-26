# frozen_string_literal: true

require 'spec_helper'

module ServiceBot
  module AiAgents
    RSpec.describe AiAgentController, type: :controller, v2_controller: true do
      routes { ServiceBot::Engine.routes }
      include ::ServiceBot::AuthHelper
      include ::ServiceBot::ServiceBotHelper

      def request_params
        { version: '_', format: :json }
      end

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'GET #index' do
        def ai_agent_params(scope:, name:)
          controller_params(resource_scope: scope, resource_name: name)
        end

        context 'with solutions/categories' do
          it 'delegates to A3RequestHandler and renders response' do
            set_run_as_user(@agent.email)
            handler = instance_double(ServiceBot::Services::A3RequestHandler)
            allow(ServiceBot::Services::A3RequestHandler).to receive(:new).and_return(handler)
            allow(handler).to receive(:execute)

            get :index, ai_agent_params(scope: 'solutions', name: 'categories')

            expect(ServiceBot::Services::A3RequestHandler).to have_received(:new).with(
              resource_scope: 'solutions',
              resource_name: 'categories',
              action: 'index',
              params: kind_of(ActionController::Parameters),
              request: kind_of(ActionDispatch::Request),
              response: kind_of(ActionDispatch::Response)
            )
            expect(handler).to have_received(:execute)
          end
        end

        context 'with service/categories' do
          it 'delegates to A3RequestHandler with service scope' do
            set_run_as_user(@agent.email)
            handler = instance_double(ServiceBot::Services::A3RequestHandler)
            allow(ServiceBot::Services::A3RequestHandler).to receive(:new).and_return(handler)
            allow(handler).to receive(:execute)

            get :index, ai_agent_params(scope: 'service', name: 'categories')

            expect(ServiceBot::Services::A3RequestHandler).to have_received(:new).with(
              hash_including(resource_scope: 'service', resource_name: 'categories')
            )
            expect(handler).to have_received(:execute)
          end
        end

        context 'when handler sets response body and content type' do
          it 'renders the handler response' do
            set_run_as_user(@agent.email)
            handler = instance_double(ServiceBot::Services::A3RequestHandler)
            allow(ServiceBot::Services::A3RequestHandler).to receive(:new).and_return(handler)
            allow(handler).to receive(:execute) do
              @controller.response.body = { categories: [] }.to_json
              @controller.response.content_type = 'application/json'
              @controller.response.status = 200
            end

            get :index, ai_agent_params(scope: 'solutions', name: 'categories')

            expect(response).to have_http_status(:ok)
            expect(response.content_type).to include('application/json')
            expect(JSON.parse(response.body)).to eq('categories' => [])
          end
        end

        context 'when handler sets blank content_type' do
          it 'returns early without double render (no_content)' do
            set_run_as_user(@agent.email)
            handler = instance_double(ServiceBot::Services::A3RequestHandler)
            allow(ServiceBot::Services::A3RequestHandler).to receive(:new).and_return(handler)
            allow(handler).to receive(:execute) do
              @controller.response.status = 404
              @controller.response.body = { error: 'Resource not found' }.to_json
              @controller.response.content_type = nil
            end

            # Use valid resource_scope (route constraint allows only solutions|service)
            get :index, ai_agent_params(scope: 'solutions', name: 'categories')

            # Early return skips render; Rails returns 204 No Content
            expect(response).to have_http_status(:no_content)
          end
        end
      end

      describe '#request_handler' do
        it 'memoizes the handler instance' do
          set_run_as_user(@agent.email)
          allow(ServiceBot::Services::A3RequestHandler).to receive(:new).and_call_original

          get :index, controller_params(resource_scope: 'solutions', resource_name: 'categories')

          expect(ServiceBot::Services::A3RequestHandler).to have_received(:new).once
        end
      end
    end
  end
end
