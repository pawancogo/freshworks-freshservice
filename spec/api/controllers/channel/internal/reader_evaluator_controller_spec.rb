# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Channel
  module Internal
    RSpec.describe ReaderEvaluatorController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      let(:location_id) { Faker::Number.number }
      let(:name_val) { Faker::Lorem.words.first }

      let(:parsed_body) do
        { all: [{ name: 'name', operator: 'is', value: name_val }, { name: 'location_id', operator: 'is', value: location_id.to_s }],
          sort_by: 'created_at', order_by: 'asc', evaluate_type: 'custom_objects', evaluate_on: location_id
        }
      end

      let(:result_data) { { 'placeholder_name_1' => 'value1', 'placeholder_name_2' => 'value2' }.with_indifferent_access }
      let(:reader_fields_mock) do
        [{ placeholder_name: 'placeholder_name_1', placeholder_value: 'placeholder_value_1' },
          { placeholder_name: 'placeholder_name_2', placeholder_value: 'placeholder_value_2' }
        ]
      end

      describe 'POST #reader_preview' do
        before do
          allow(controller).to receive(:reader_fields).with(location_id.to_i).and_return([reader_fields_mock])
        end

        context 'when evaluate_type is "custom_objects"' do
          it 'renders transformed placeholder values' do
            allow(controller).to receive(:preview_result_data).and_return(result_data)
            post :reader_preview, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body)).to eq({ 'placeholder_value_1' => 'value1', 'placeholder_value_2' => 'value2' })
          end
        end

        context 'when evaluate_type is invalid' do
          let(:parsed_body) { { all: [{ name: 'field1', value: 'value1' }], evaluate_type: 'invalid_type' } }
          it 'returns an empty response' do
            post :reader_preview, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(response).to have_http_status(:ok)
            expect(response.body).to eq('{}')
          end
        end
      end

      describe 'POST #evaluate_reader' do
        context 'when required parameters are missing' do
          let(:parsed_body) { {} }

          it 'returns an unprocessable entity response' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end

        context 'when lego_entity is nil' do
          let(:parsed_body) do
            { all: [{ name: 'name', operator: 'is', value: name_val }],
              evaluate_on: Faker::Number.number,
              sort_by: 'created_at',
              order_by: 'asc' }
          end

          before do
            allow(Lego::LegoRecord).to receive(:where).and_return(double(data: []))
          end

          it 'renders null response as JSON' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(response.body).to eq('null') # Validate the rendered JSON
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when lego_entity is blank' do
          let(:parsed_body) { { evaluate_on: Faker::Number.number, all: [] } }
          before do
            allow(Lego::LegoRecord).to receive(:where).and_return(double(data: []))
          end

          it 'renders an error response as JSON' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end

        context 'when conditions are invalid' do
          let(:parsed_body) do
            { all: [{ name: 'invalid_field', operator: 'is', value: name_val }], evaluate_on: Faker::Number.number }
          end

          before do
            allow(controller).to receive(:field_hash).and_return([{}, { 'name' => 'string' }, 'lego_entity', {}])
            allow(Lego::LegoRecord).to receive(:where).and_return(double(data: []))
          end

          it 'returns an empty response' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(assigns(:response_data)).to eq({})
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when conditions are valid' do
          let(:parsed_body) do
            { all: [
              { name: 'name', operator: 'is', value: name_val },
              { name: 'location_id', operator: 'is', value: location_id.to_s }
            ],
              evaluate_on: Faker::Number.number,
              sort_by: 'created_at',
              order_by: 'asc'
            }.deep_stringify_keys
          end

          let(:mock_data) { [double(data: { 'field1' => 'value1' })] }
          let(:lego_record_mock) { double('LegoRecord', data: mock_data) }

          before do
            stub_const('FIELD_TYPES', { number: 'number', string: 'string' })
            allow(controller).to receive(:field_hash).and_return([{}, { 'name' => 'string', 'location_id' => 'number' }, 'lego_entity', {}])
            allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_mock)
            allow(controller).to receive(:field_value).and_return({ name: name_val, location_id: location_id })
          end

          it 'processes conditions and returns the result data' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(assigns(:response_data)).to eq({ name: name_val, location_id: location_id })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when condition has nested rules' do
          let(:parsed_body) do
            { all: [{ name: 'field_with_nested', nested_rules: [{ '1' => 'value1' }, { '2' => 'value2' }] }], evaluate_on: Faker::Number.number }
          end

          let(:mock_data) { [double(data: { 'field1' => 'value1' })] }
          let(:lego_record_mock) { double('LegoRecord', data: mock_data) }

          before do
            allow(controller).to receive(:field_hash).and_return([{}, { 'field_with_nested' => 'string' }, 'lego_entity', {}])
            allow(controller).to receive(:filter_nested_query).and_return({ 'nested_query' => 'value' })
            allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_mock)
            allow(controller).to receive(:field_value).and_return({ field_with_nested: 'nested_value' })
          end

          it 'processes nested rules and returns the result data' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(assigns(:response_data)).to eq({ field_with_nested: 'nested_value' })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when condition value is a number' do
          let(:parsed_body) do
            { all: [{ name: 'numeric_field', value: Faker::Number.number }], evaluate_on: Faker::Number.number }
          end

          let(:mock_data) { [double(data: { 'field1' => 'value1' })] }
          let(:lego_record_mock) { double('LegoRecord', data: mock_data) }

          before do
            stub_const('FIELD_TYPES', { number: 'number', string: 'string' })
            allow(controller).to receive(:field_hash).and_return([{}, { 'numeric_field' => 'number' }, 'lego_entity', {}])
            allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_mock)
            allow(controller).to receive(:field_value).and_return({ numeric_field: parsed_body[:all].first[:value] })
          end

          it 'processes numeric values correctly' do
            post :evaluate_reader, params: construct_params(id: 0)[:params], body: parsed_body.to_json
            expect(assigns(:response_data)).to eq({ numeric_field: parsed_body[:all].first[:value] })
            expect(response).to have_http_status(:ok)
          end
        end
      end

      describe '#process_condition' do
        before do
          stub_const('FIELD_TYPES', { number: 'number', string: 'string' })
        end

        let(:field_hash) { { 'field1' => 'number', 'field2' => 'string' } }
        let(:query) { {} }

        context 'when condition value is present and field type is number' do
          let(:field_hash) { { 'field1' => Lego::Constants::FIELD_TYPES[:number] } }
          let(:condition) { { name: 'field1', value: Faker::Number.number.to_s } }

          it 'adds the condition as an integer to the query' do
            controller.send(:process_condition, condition, field_hash, query)
            expect(query).to eq('field1' => condition[:value].to_i)
          end
        end

        context 'when condition has nested rules' do
          let(:nested_rules) { [{ '1' => 'value1' }, { '2' => 'value2' }] }
          let(:condition) { { name: 'field2', nested_rules: nested_rules } }

          before do
            allow(controller).to receive(:filter_nested_query).and_return({ 'nested_query' => 'value' })
          end

          it 'calls handle_nested_rules and merges the result into the query' do
            controller.send(:process_condition, condition, field_hash, query)
            expect(query).to eq({ 'nested_query' => 'value' })
          end
        end

        context 'when condition value is present and field type is not number' do
          let(:condition) { { name: 'field2', value: 'string_value' } }

          it 'adds the condition as a string to the query' do
            controller.send(:process_condition, condition, field_hash, query)
            expect(query).to eq('field2' => 'string_value')
          end
        end

        context 'when condition value is not present and no nested rules' do
          let(:condition) { { name: 'field2', value: nil } } # Explicitly set value to nil
          let(:field_hash) { { 'field2' => Lego::Constants::FIELD_TYPES[:string] } }
          let(:query) { {} }

          it 'sets the key in the query with a nil value' do
            controller.send(:process_condition, condition, field_hash, query)
            expect(query).to eq('field2' => nil) # Reflect the current behavior
          end
        end
      end

      describe '#handle_nested_rules' do
        let(:condition) { { nested_rules: [{ '1' => 'value1' }, { '2' => 'value2' }] } }
        let(:field_hash) { {} }
        let(:query) { {} }

        before do
          allow(controller).to receive(:filter_nested_query).and_return({ 'nested_query' => 'value' })
        end

        it 'transforms nested_rules keys to integers and updates the condition' do
          controller.send(:handle_nested_rules, condition, field_hash, query)
          expect(condition[:nested_rules]).to eq([{ 1 => 'value1' }, { 2 => 'value2' }])
          expect(query).to eq({ 'nested_query' => 'value' })
        end
      end

      describe '#execute_query' do
        let(:lego_entity) { 'test_lego_entity' }
        let(:query) { { 'field1' => 'value1' } }
        let(:lego_entity_data) { { 'key' => 'value' } }
        let(:field_hash) { { 'field1' => 'string' } }
        let(:result) { {} }

        before do
          allow(controller).to receive(:change_reader_query).with(lego_entity_data, query)
          allow(controller).to receive(:field_value).and_return({ 'field1' => 'processed_value' })
          controller.instance_variable_set(:@parsed_body, { sort_by: 'created_at', order_by: 'asc' })
        end

        context 'when data is present' do
          let(:mock_data) { [double(data: { 'field1' => 'value1' })] }
          let(:lego_record_mock) { double('LegoRecord', data: mock_data) }

          before do
            allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_mock)
          end

          it 'processes the data and returns the result' do
            result_data = controller.send(:execute_query, lego_entity, query, lego_entity_data, field_hash)
            expect(result_data).to eq({ 'field1' => 'processed_value' })
            expect(controller).to have_received(:change_reader_query).with(lego_entity_data, query)
          end
        end

        context 'when data is blank' do
          let(:mock_data) { [] }
          let(:lego_record_mock) { double('LegoRecord', data: mock_data) }

          before do
            allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_mock)
          end

          it 'returns the original result without processing' do
            result_data = controller.send(:execute_query, lego_entity, query, lego_entity_data, field_hash)
            expect(result_data).to eq(result)
            expect(controller).to have_received(:change_reader_query).with(lego_entity_data, query)
          end
        end
      end

      describe 'POST #reader_metadata' do
        let(:valid_bo_ids) { [1, 2, 3] }
        let(:parsed_body) { { bo_ids: valid_bo_ids }.to_json }
        let(:expected_result) { 'expected_result' }
        before do
          allow_any_instance_of(Channel::Internal::ReaderEvaluatorController).to receive(:fetch_reader_fields)
                                                                                .and_return({})
        end

        context 'when bo_ids are valid' do
          before do
            allow_any_instance_of(Channel::Internal::ReaderEvaluatorController).to receive(:fetch_reader_fields)
                                                                                  .with(valid_bo_ids)
                                                                                  .and_return(expected_result)
          end

          it 'returns the reader fields for valid bo_ids' do
            post :reader_metadata, params: controller_params[:params], body: parsed_body
            expect(response).to have_http_status(:ok)
            expect(assigns(:response_data)).to eq(expected_result)
          end
        end

        context 'when the request body is not valid JSON' do
          let(:parsed_body) { 'invalid_json' }

          it 'returns a bad request error' do
            expect do
              post :reader_metadata, params: controller_params[:params], body: parsed_body
            end.to raise_error(ActionDispatch::Http::Parameters::ParseError)
          end
        end
      end

    end
  end
end
