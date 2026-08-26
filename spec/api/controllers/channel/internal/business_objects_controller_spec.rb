# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe BusinessObjectsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include ::Itil::BoLegoHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#business_objects' do
        before(:each) do
          Account.current.features.business_object.create if !Account.current.features_included?(:business_object)
        end

        let(:expected_keys) { %w[version data identity_field_value bo_display_id] }

        def create_business_object(**overrides)
          Account.current.business_objects.new.tap do |business_object|
            business_object.lego_entity_id = (overrides[:lego_entity_id] or Faker::Number.number(digits: 6))
            business_object.title = (overrides[:title] or Faker::Lorem.characters(number: 10))
            business_object.id_field = overrides.fetch(:id_field, true)
            business_object.last_updated_user_id = Account.current.users.first.id
            business_object.workspace_id = overrides[:workspace_id] if overrides[:workspace_id]
            business_object.save
          end
        end

        it 'filter records returns 403 when Business Object feature is not present' do
          Account.current.features.business_object.destroy
          dummy_bo = create_business_object
          local_ent_data = dummy_lego_entity_data
          local_ent_data['fields'] = []
          local_ent_data['fields'].push(dummy_entity_field_data)
          local_entity = Lego::LegoEntity.new(local_ent_data)
          local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
          local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
          allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
          allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
          allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
          stub_public_api
          get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") })[:params]
          expect(response).to have_http_status(:forbidden)
          dummy_bo.delete
        end

        it 'filter records returns 400 when query is blank' do
          dummy_bo = create_business_object
          local_ent_data = dummy_lego_entity_data
          local_ent_data['fields'] = []
          local_ent_data['fields'].push(dummy_entity_field_data)
          local_entity = Lego::LegoEntity.new(local_ent_data)
          local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
          local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
          allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
          allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
          allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
          stub_public_api
          get :filter_records, params: controller_params({ id: dummy_bo.id, query: () })[:params]
          expect(response).to have_http_status(:bad_request)
          dummy_bo.delete
        end

        it 'filter records' do
          dummy_bo = create_business_object
          local_ent_data = dummy_lego_entity_data
          local_ent_data['fields'] = []
          local_ent_data['fields'].push(dummy_entity_field_data)
          local_entity = Lego::LegoEntity.new(local_ent_data)
          local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
          local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
          allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
          allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
          allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
          stub_public_api
          get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['records'].size).to eq(1)
          expect(parsed_response['records'].first.keys).to match_array(expected_keys)
          expect(parsed_response['records'].first['data'].keys.first).to eq(local_entity.fields.first.name)
          expect(parsed_response['records'].first['data'].values.first).to eq(local_records.data.first.data.values.first)
          dummy_bo.delete
        end

        it 'filter records when there is no response from lego' do
          dummy_bo = create_business_object
          local_ent_data = dummy_lego_entity_data
          local_ent_data['fields'] = []
          local_ent_data['fields'].push(dummy_entity_field_data)
          local_entity = Lego::LegoEntity.new(local_ent_data)
          local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
          local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
          allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
          allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
          allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
          stub_public_api
          allow_any_instance_of(Channel::Internal::BusinessObjectsController).to receive(:fetch_lego_records).and_return(false)
          get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
          expect(response).to have_http_status(:internal_server_error)
        end

        it 'filter records when there is response with errors from lego' do
          dummy_bo = create_business_object
          local_ent_data = dummy_lego_entity_data
          local_ent_data['fields'] = []
          local_ent_data['fields'].push(dummy_entity_field_data)
          local_entity = Lego::LegoEntity.new(local_ent_data)
          local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
          local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
          allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
          allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
          allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
          stub_public_api
          allow_any_instance_of(Channel::Internal::BusinessObjectsController).to receive(:fetch_lego_records).and_return({ 'error': 'Record Not Found' })
          get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
          expect(response).to have_http_status(:bad_request)
        end

        it 'filter records with form_options' do
         dummy_bo = create_business_object
         local_ent_data = dummy_lego_entity_data
         local_ent_data['fields'] = []
         local_ent_data['fields'].push(dummy_entity_field_data)
         local_ent_data['form_options']['fs_identity_fields'] = 'test'
         local_entity = Lego::LegoEntity.new(local_ent_data)
         local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
         local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
         allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
         allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
         allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
         stub_public_api
         allow_any_instance_of(Channel::Internal::BusinessObjectsController).to receive(:lego_entity).and_return(local_entity)
         get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
         expect(response).to have_http_status(:ok)
         expect(parsed_response['records'].size).to eq(1)
         expect(parsed_response['records'].first.keys).to match_array(expected_keys)
         expect(parsed_response['records'].first['data'].keys.first).to eq(local_entity.fields.first.name)
         expect(parsed_response['records'].first['data'].values.first).to eq(local_records.data.first.data.values.first)
         dummy_bo.delete
        end

        it 'returns business objects with id_field: true in the expected format' do
          dummy_bo = create_business_object(id:1, title: 'Invoice', workspace_id: 1)
          dummy_bo1 = create_business_object(id:1, title: 'Contract', workspace_id: 2)
          dummy_bo2 = create_business_object(id:1, title: 'Hotel', workspace_id: 2, id_field: false)

          begin
            stub_public_api
            get :index, params: controller_params[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['business_objects']).to match_array([
                                                                 { 'id' => dummy_bo.id, 'title' => dummy_bo.title, 'workspace_id' => dummy_bo.workspace_id },
                                                                 { 'id' => dummy_bo1.id, 'title' => dummy_bo1.title, 'workspace_id' => dummy_bo1.workspace_id }
                                                               ])
          ensure
            dummy_bo.delete
            dummy_bo1.delete
            dummy_bo2.delete
          end
        end

        it 'returns an empty array if there are no id_field objects' do
          dummy_bo = create_business_object(id:1, title: 'Hotel', workspace_id: 2, id_field: false)

          begin
            stub_public_api
            get :index, params: controller_params[:params]

            expect(response).to have_http_status(:ok)
            expect(parsed_response['business_objects']).to eq([])
          ensure
            dummy_bo.delete
          end
        end

      end
    end
  end
end
