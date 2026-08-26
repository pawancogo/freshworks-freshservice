# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Channel
  module Internal
    RSpec.describe LookupController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'POST #get_lookup_metadata' do
        let(:valid_params) do
          {
            module_type: 'ticket',
            workspace_id: Workspace.primary_workspace_display_id,
            data: {
              actions: [{ name: 'mstf_01', field_type: 'custom_multi_dropdown', value: '1' }]
            }
          }
        end

        let(:invalid_params) do
          {
            workspace_id: Workspace.primary_workspace_display_id,
            data: { actions: [{ name: 'invalid' }] }
          }
        end

        context 'when module_type is present' do
          it 'returns the updated filtered JSON data in the response' do
            allow(controller).to receive(:meta_data_lookup_fields_ws).and_return(true)
            post :get_lookup_metadata, params: valid_params, format: 'json'

            expect(assigns(:response_data)).to eq(valid_params.deep_symbolize_keys.except(:workspace_id))
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when module_type is missing or blank' do
          it 'renders an error when module_type is missing' do
            post :get_lookup_metadata, params: { workspace_id: Workspace.primary_workspace_display_id }

            expect(assigns(:response_data)).to eq({ error: true, message: 'Missing required parameter: module_type' }.to_json)
            expect(response).to have_http_status(:unprocessable_entity)
          end

          it 'renders an error when module_type is blank' do
            post :get_lookup_metadata, params: { module_type: '', workspace_id: Workspace.primary_workspace_display_id }

            expect(assigns(:response_data)).to eq({ error: true, message: 'Missing required parameter: module_type' }.to_json)
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end
      end

      describe 'POST #reader' do
        let(:valid_params) do
          {
            workspace_id: Workspace.primary_workspace_display_id,
            all: [
              {
                name: Faker::Lorem.word,
                value: Faker::Number.digit,
              }
            ],
            evaluate_on: Faker::Number.number(digits: 8).to_i,
            label_id: Faker::Number.non_zero_digit
          }
        end

        let(:expected_arguments) do
          valid_params.except(:workspace_id).deep_symbolize_keys
        end

        let(:expected_result) do
          { result: 'success' }
        end

        context 'when the JSON is valid and properly filtered' do
          before do
            allow_any_instance_of(Channel::Internal::LookupController).to receive(:meta_values)
                                                                            .with(expected_arguments)
                                                                            .and_return(expected_result)
          end

          it 'calls meta_values with filtered_json_data and renders the response' do
            post :reader, params: valid_params, as: :json

            expect(response).to have_http_status(:ok)
            expect(assigns(:response_data)).to eq(expected_arguments)
          end
        end

        context 'when the request body contains invalid evaluate_type' do
          let(:invalid_params) do
            {
              workspace_id: Faker::Number.number(digits: 8).to_i,
              all: [{ name: 'field1', value: 'value1' }],
              evaluate_type: 'invalid_type'
            }
          end

          let(:expected_response) do
            invalid_params.except(:workspace_id).merge(meta_data: {}).to_json
          end

          it 'returns the response after adding meta_data in request' do
            post :reader, params: invalid_params, as: :json
            expect(response).to have_http_status(:ok)
            expect(response.body).to eq(expected_response)
          end
        end
      end
    end
  end
end
