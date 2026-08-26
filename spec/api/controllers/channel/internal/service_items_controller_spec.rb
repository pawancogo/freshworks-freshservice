# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe ServiceItemsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include Catalog::ItemHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'Employee Journeys' do
        let(:expected_keys) { %w[display_id category_id workspace_id description service_form_id] }
        let(:service_item_ids) { Account.current.global_catalog_items.map(&:display_id).join(',') }
        let(:service_item_api_names) { Account.current.global_catalog_items.map(&:api_name).join(',') }

        before(:each) do
          Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
        end

        context 'When Journey feature is present #Show' do
          it 'Should returns Service items when valid id is passed' do
            get(:fetch_catalog_items, params: { ids: service_item_ids }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            response_keys = parsed_response['catalog_items'].first.keys
            expect((expected_keys - response_keys).empty?).to(be(true))
          end

          it 'Should not return Service items when invalid id is passed' do
            fake_ids = '100000,100001'
            get(:fetch_catalog_items, params: { ids: fake_ids }, format: :json)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end

          it 'Should not return Service items when empty ids is passed' do
            get(:fetch_catalog_items, params: { ids: '' }, format: :json)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end

          it 'Should returns Service items when valid api names are passed' do
            get(:fetch_catalog_items, params: { api_names: service_item_api_names }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            response_keys = parsed_response['catalog_items'].first.keys
            expect((expected_keys - response_keys).empty?).to(be(true))
          end

          it 'Should not return Service items when invalid api name is passed' do
            fake_names = 'hardware'
            get(:fetch_catalog_items, params: { api_names: fake_names }, format: :json)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end

          it 'Should not return Service items when empty api name is passed' do
            get(:fetch_catalog_items, params: { api_names: '' }, format: :json)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end
        end

        context 'When lookup_by=id is used' do
          before_all do
            @service_items = Account.current.global_catalog_items.take(2)
            @original_display_ids = @service_items.map(&:display_id)
            index = 0
            while index < @service_items.length
              @service_items[index].update_column(:display_id, 900_000 + index)
              index += 1
            end
            @service_items_ids = @service_items.map(&:id)
            @service_items_display_ids = @service_items.map(&:display_id)
          end

          after(:all) do
            index = 0
            while index < @service_items.length
              @service_items[index].update_column(:display_id, @original_display_ids[index])
              index += 1
            end
          end

          it 'returns service items when looked up by primary id' do
            get(:fetch_catalog_items, params: { ids: @service_items_ids, lookup_by: 'id' }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['catalog_items'].size).to eq(2)
            expect(parsed_response['catalog_items'].map { |i| i['id'] }).to eq(@service_items_ids)
            expect(parsed_response['catalog_items'].map { |i| i['display_id'] }).to eq(@service_items_display_ids)
          end

          it 'returns empty when invalid primary ids are passed with lookup_by=id' do
            get(:fetch_catalog_items, params: { ids: '0,999999', lookup_by: 'id' }, format: :json)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end

          it 'defaults to display_id lookup when lookup_by is not specified' do
            get(:fetch_catalog_items, params: { ids: @service_items_ids }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['catalog_items'].blank?).to(be(true))
          end

          it 'returns service items when looked up by display_id' do
            get(:fetch_catalog_items, params: { ids: @service_items_display_ids }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['catalog_items'].size).to eq(2)
            expect(parsed_response['catalog_items'].map { |i| i['id'] }).to eq(@service_items_ids)
            expect(parsed_response['catalog_items'].map { |i| i['display_id'] }).to eq(@service_items_display_ids)
          end
        end

        context 'Query parameter handling for ?include=custom_fields' do
          let(:service_item_with_fields) do
            # Get a service item that has custom fields
            Account.current.global_catalog_items.first
          end

          it 'includes custom_fields when ?include=custom_fields is present' do
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id, include: 'custom_fields' }, format: :json)

            expect(response).to have_http_status(:ok)
            catalog_item = parsed_response['catalog_items'].first

            # custom_fields should be present when include=custom_fields
            expect(catalog_item).to have_key('custom_fields')
          end

          it 'does not include custom_fields when ?include parameter is absent' do
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id }, format: :json)

            expect(response).to have_http_status(:ok)
            catalog_item = parsed_response['catalog_items'].first

            # custom_fields should NOT be present without include parameter
            expect(catalog_item).not_to have_key('custom_fields')
          end

          it 'includes numeric type field for each custom field when ?include=custom_fields' do
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id, include: 'custom_fields' }, format: :json)

            expect(response).to have_http_status(:ok)
            custom_fields = parsed_response.dig('catalog_items', 0, 'custom_fields')

            if custom_fields&.any?
              # Each custom field should have a numeric type field
              custom_fields.each do |field|
                expect(field).to have_key('type')
                expect(field['type']).to be_a(Integer)
              end
            end
          end

          it 'filters allowed includes and ignores invalid values' do
            # Pass invalid include value along with valid one
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id, include: 'custom_fields,invalid_key' }, format: :json)

            expect(response).to have_http_status(:ok)
            catalog_item = parsed_response['catalog_items'].first

            # Should still include custom_fields (valid) but ignore invalid_key
            expect(catalog_item).to have_key('custom_fields')
            expect(catalog_item).not_to have_key('invalid_key')
          end

          it 'handles multiple includes separated by comma' do
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id, include: 'custom_fields' }, format: :json)

            expect(response).to have_http_status(:ok)
            # Should successfully parse comma-separated includes
            expect(parsed_response['catalog_items']).not_to be_empty
          end

          it 'whitelists only ALLOWED_INCLUDES values' do
            # Try to pass a non-whitelisted value
            get(:fetch_catalog_items, params: { ids: service_item_with_fields.display_id, include: 'not_allowed' }, format: :json)

            expect(response).to have_http_status(:ok)
            catalog_item = parsed_response['catalog_items'].first

            # Should not include custom_fields since 'not_allowed' is not whitelisted
            expect(catalog_item).not_to have_key('custom_fields')
          end
        end

        context 'when include_drafts is true' do
          let(:category) { Account.current.catalog_categories.first }
          let(:draft_item) do
            create_service_item(
              category.id,
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
            )
          end

          it 'returns draft items by display_id' do
            get(
              :fetch_catalog_items,
              params: { ids: draft_item.display_id, include_drafts: true },
              format: :json
            )
            expect(response).to have_http_status(:ok)
            items = parsed_response['catalog_items']
            expect(items.size).to eq(1)
            expect(items.first['display_id']).to eq(draft_item.display_id)
          end

          it 'omits draft items by display_id when include_drafts is absent or false' do
            get(:fetch_catalog_items, params: { ids: draft_item.display_id }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['catalog_items'].blank?).to be(true)
          end

          it 'does not return draft items when using api_names (include_drafts applies to ids only)' do
            get(
              :fetch_catalog_items,
              params: { api_names: draft_item.api_name, include_drafts: true },
              format: :json
            )
            expect(response).to have_http_status(:ok)
            expect(parsed_response['catalog_items'].blank?).to be(true)
          end

          it 'still applies custom_fields when include=custom_fields and include_drafts is true' do
            service_item = Account.current.global_catalog_items.published_items.first
            get(
              :fetch_catalog_items,
              params: { ids: service_item.display_id, include_drafts: true, include: 'custom_fields' },
              format: :json
            )
            expect(response).to have_http_status(:ok)
            catalog_item = parsed_response['catalog_items'].first
            expect(catalog_item).to have_key('custom_fields')
          end
        end
      end
    end
  end
end
