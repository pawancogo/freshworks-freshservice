# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe RequestersController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include UsersHelper

      before do
        setup
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#fetch_requesters' do
        let(:requester1) { add_new_user(@account) }

        it 'returns empty array when ids is blank and private_api' do
          allow_any_instance_of(RequestersController).to receive(:private_api?).and_return(true)
          get :fetch_requesters, params: { ids: '' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requesters']).to be_empty
        end

        it 'returns empty array when ids is blank and not private_api' do
          allow_any_instance_of(RequestersController).to receive(:private_api?).and_return(false)
          get :fetch_requesters, params: { ids: '' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requesters']).to be_empty
        end

        it 'returns requesters with valid ids and includes meta when private_api' do
          allow_any_instance_of(RequestersController).to receive(:private_api?).and_return(true)
          get :fetch_requesters, params: { ids: requester1.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requesters'].size).to eq(1)
          expect(parsed_response['meta']).to be_present
        end

        it 'does not include meta when not private_api' do
          allow_any_instance_of(RequestersController).to receive(:private_api?).and_return(false)
          get :fetch_requesters, params: { ids: requester1.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']).to be_nil
        end
      end

      describe '#index' do

        let(:department_id) { @account.departments.first.id }
        let(:it_agent_role_id) { Role.find_by(name: 'IT Agent').id }

        context 'when user-context not set' do
          it 'should not check for privilege if user context is not set' do
            get(:index, params: controller_params(include_agents: true)[:params])
            assert_response(200)
          end

          it 'should not check for view_agents privilege when filtering users' do
            get :index, params: controller_params(query: ("department_id:#{department_id}"), include_agents: true)[:params]
            assert_response(200)
          end

        end

        context 'when user-context set' do

          it 'should return access denied error if agent does not have privilege' do
            test_user = add_test_agent(@account, role: Role.find_by(name: 'Business Agent').id) # agent with no view_ci priv & no view_agent priv
            @request.headers['run-as-user'] = test_user.id
            get(:index, params: controller_params(include_agents: true)[:params])
            assert_response(403)
          end

          it 'should return 200 response if user has both view_ci and view_agents privilege' do
            @request.headers['run-as-user'] = @agent&.id # admin user
            get(:index, params: controller_params(include_agents: true)[:params])
            assert_response(200)
          end

          it 'should return 200 response even if user has view_ci privilege' do
            test_user = add_test_agent(@account, role: it_agent_role_id) # view_ci role agent
            @request.headers['run-as-user'] = test_user.id
            get(:index, params: controller_params(include_agents: true)[:params])
            assert_response(200)
          end

          it 'should return 200 response when filtering users even if user has view_ci privilege' do
            test_user = add_test_agent(@account, role: it_agent_role_id) # view_ci role agent
            @request.headers['run-as-user'] = test_user.id
            get :index, params: controller_params(query: ("department_id:#{department_id}"), include_agents: true)[:params]
            assert_response(200)
          end

        end

      end
    end
  end
end
