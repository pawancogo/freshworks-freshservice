# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe DepartmentsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#departments' do
        let(:expected_keys) { %w[description custom_fields id name created_at updated_at head_name prime_user_id prime_user_name domains head_user_id workspace_id] }
        let(:departments) { Account.current.departments }

        it 'returns departments when journeys feature is not present' do
          Account.current.features.journeys.destroy if Account.current.features_included?(:journeys)
          get(:index, params: controller_params(ids: [departments.first.id.to_s, departments.second.id.to_s])[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['departments'].size).to eq(2)
        end

        it 'should not return bad_request without ids and names in params' do
          get(:index, params: controller_params[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['departments'].size).to eq(Account.current.departments.size)
          expect(parsed_response['departments'].first.keys).to match_array(expected_keys)
        end

        it 'returns list of departments when names is passed in params' do
          get(:index, params: controller_params(names: "#{departments.first.name}, #{departments.last.name}")[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['departments'].size).to eq(2)
          expect(parsed_response['departments'].first.keys).to match_array(expected_keys)
          expect(parsed_response['departments'].first['name']).to eq(departments.first.name)
          expect(parsed_response['departments'].second['name']).to eq(departments.last.name)
        end

        it 'returns list of departments when ids passed in params' do
          first_department_id = departments.first.id
          second_department_id = departments.second.id
          get(:index, params: controller_params(ids: [first_department_id.to_s, second_department_id.to_s])[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['departments'].size).to eq(2)
          expect(parsed_response['departments'].first.keys).to match_array(expected_keys)
          expect(parsed_response['departments'].first['id']).to eq(departments.first.id)
          expect(parsed_response['departments'].second['id']).to eq(departments.second.id)
        end

        it 'returns a particualr department' do
          department_id = Account.current.departments.first.id
          get(:show, params: controller_params(id: department_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response.size).to eq(1)
          expect(parsed_response['department'].keys).to match_array(expected_keys)
          expect(parsed_response['department']['id']).to eq(departments.first.id)
        end
      end
    end
  end
end
