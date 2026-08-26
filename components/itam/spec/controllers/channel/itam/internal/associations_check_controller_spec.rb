# frozen_string_literal: true

require_relative '../../../../spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

RSpec.describe Channel::Itam::Internal::AssociationsCheckController, type: :controller do
  routes { Itam::Engine.routes }

  include ::Channel::Internal::AuthHelper

  let(:account) { @account }
  let(:user) { add_test_agent(account) }

  before(:each) do
    account.make_current
    user.make_current
    stub_private_api
    @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
    request.accept = 'application/json'
  end

  describe 'GET #associations_check' do
    let(:vendor_type) { Itam::Constants::ENTITY_TYPES[:vendor] }
    let(:software_component_type) { Itam::Constants::ENTITY_TYPES[:software_component] }
    let(:hardware_model_type) { Itam::Constants::ENTITY_TYPES[:hardware_model] }
    let(:physical_subtype_type) { Itam::Constants::ENTITY_TYPES[:physical_subtype] }

    context 'with valid parameters' do
      context 'for vendor type' do
        it 'returns associations count for single vendor ID' do
          allow(Pom::PurchaseOrder).to receive_message_chain(:where, :count).and_return(2)
          allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(3)

          get :associations_check, params: { type: vendor_type, type_id: '1' }

          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['purchase_orders']).to eq(2)
          expect(json_response['contracts']).to eq(3)
          expect(json_response['service_items']).to eq(0)
        end

        it 'returns associations count for multiple vendor IDs' do
          allow(Pom::PurchaseOrder).to receive_message_chain(:where, :count).and_return(5)
          allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(4)

          get :associations_check, params: { type: vendor_type, type_id: '1,2,3' }

          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['purchase_orders']).to eq(5)
          expect(json_response['contracts']).to eq(4)
        end
      end

      context 'for software_component type' do
        it 'returns associations count' do
          allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(2)
          allow(Catalog::Item).to receive_message_chain(:where, :count).and_return(5)

          get :associations_check, params: { type: software_component_type, type_id: '10' }

          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['purchase_orders']).to eq(0)
          expect(json_response['contracts']).to eq(2)
          expect(json_response['service_items']).to eq(5)
        end
      end

      context 'for hardware_model type' do
        it 'returns associations count' do
          allow(Catalog::Item).to receive_message_chain(:where, :count).and_return(7)

          get :associations_check, params: { type: hardware_model_type, type_id: '20' }

          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['purchase_orders']).to eq(0)
          expect(json_response['contracts']).to eq(0)
          expect(json_response['service_items']).to eq(7)
        end
      end

      context 'for physical_subtype type' do
        it 'returns associations count' do
          allow(Catalog::Item).to receive_message_chain(:where, :count).and_return(3)

          get :associations_check, params: { type: physical_subtype_type, type_id: '30' }

          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['purchase_orders']).to eq(0)
          expect(json_response['contracts']).to eq(0)
          expect(json_response['service_items']).to eq(3)
        end
      end
    end

    context 'with invalid parameters' do
      context 'when type is missing' do
        it 'returns validation error' do
          get :associations_check, params: { type_id: '1' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
          expect(json_response['errors'].first['field']).to eq('type')
        end
      end

      context 'when type_id is missing' do
        it 'returns validation error' do
          get :associations_check, params: { type: vendor_type }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
          error_fields = json_response['errors'].map { |e| e['field'] }
          expect(error_fields).to include('type_id')
        end
      end

      context 'when type is invalid' do
        it 'returns validation error for non-existent type' do
          get :associations_check, params: { type: 999, type_id: '1' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
          expect(json_response['errors'].first['field']).to eq('type')
        end

        it 'returns validation error for non-numeric type' do
          get :associations_check, params: { type: 'invalid', type_id: '1' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
          expect(json_response['errors'].first['field']).to eq('type')
        end

        it 'returns validation error for negative type' do
          get :associations_check, params: { type: -1, type_id: '1' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
          expect(json_response['errors'].first['field']).to eq('type')
        end
      end

      context 'when type_id is invalid' do
        it 'returns validation error for non-numeric type_id' do
          get :associations_check, params: { type: vendor_type, type_id: 'abc' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
        end

        it 'returns validation error for negative type_id' do
          get :associations_check, params: { type: vendor_type, type_id: '-1' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
        end

        it 'returns validation error for mixed valid and invalid type_ids' do
          get :associations_check, params: { type: vendor_type, type_id: '1,abc,3' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
        end

        it 'returns validation error for zero type_id' do
          get :associations_check, params: { type: vendor_type, type_id: '0' }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
        end
      end

      context 'when type_id exceeds maximum limit' do
        it 'returns validation error' do
          type_ids = (1..101).to_a.join(',')
          get :associations_check, params: { type: vendor_type, type_id: type_ids }

          expect(response).to have_http_status(:bad_request)
          json_response = JSON.parse(response.body)
          expect(json_response['errors']).to be_present
        end
      end
    end

    context 'when service returns error' do
      it 'returns not found for invalid entity type from service' do
        allow(Pom::PurchaseOrder).to receive_message_chain(:where, :count).and_return(0)
        allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(0)
        allow_any_instance_of(Channel::AssociationsCheckService).to receive(:call).and_return({ error: 'Invalid entity type' })

        get :associations_check, params: { type: vendor_type, type_id: '1' }

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
