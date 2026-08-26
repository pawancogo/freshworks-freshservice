# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe AssetsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#assets' do

        it 'returns 400 without ids' do
          get(:index, params: controller_params[:params])
          response_data = JSON.parse(response.body)
          assert_response(400)
          expect('blank_display_id').to(eq(response_data['code']))
        end

        it 'returns list of multiple assets as passed in params' do
          expected_assets_keys = %w[name asset_type_id asset_tag impact description end_of_life discovery_enabled usage_type created_by_source created_by_user created_at last_updated_by_source last_updated_by_user updated_at sources location_id department_id agent_id user_id group_id assigned_on author_type id display_id device42_id workspace_id]
          assets = @account.config_items
          first_asset_id = assets.first.id
          second_asset_id = assets.second.id
          get(:index, params: controller_params(display_id: "#{first_asset_id}, #{second_asset_id}", workspace_id: 2)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['assets'].size).to eq(2)
          expect(parsed_response['assets'].first.keys).to match_array(expected_assets_keys)
        end

        it 'returns list of multiple assets as passed in params without ws' do
          expected_assets_keys = %w[name asset_type_id asset_tag impact description end_of_life discovery_enabled usage_type created_by_source created_by_user created_at last_updated_by_source last_updated_by_user updated_at sources location_id department_id agent_id user_id group_id assigned_on author_type id display_id device42_id workspace_id]
          assets = @account.config_items
          first_asset_id = assets.first.id
          second_asset_id = assets.second.id
          get(:index, params: controller_params(display_id: "#{first_asset_id}, #{second_asset_id}")[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['assets'].size).to eq(2)
          expect(parsed_response['assets'].first.keys).to match_array(expected_assets_keys)
        end

        it 'returns a particualr asset' do
          expected_asset_keys = %w[attachments cloud_files name asset_type_id asset_tag impact description end_of_life discovery_enabled usage_type created_by_source created_by_user created_at last_updated_by_source last_updated_by_user updated_at sources location_id department_id agent_id user_id group_id assigned_on author_type id display_id device42_id workspace_id]
          asset_id = @account.config_items.first.id
          get(:show, params: controller_params(id: asset_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response.size).to eq(1)
          expect(parsed_response['asset'].keys).to match_array(expected_asset_keys)
        end

        it 'returns 404 when asset is not present' do
          asset_id = (@account.config_items.maximum(:id) || 0) + 1
          get(:show, params: controller_params(id: asset_id)[:params])
          expect(response).to have_http_status(:not_found)
        end
      end

      describe '#fetch_services' do
        let(:service1) { @account.config_items.first }
        let(:service2) { @account.config_items.second }

        it 'fetches services by display_id' do
          get(:fetch_services, params: { ids: "#{service1.display_id},#{service2.display_id}", field_name: 'display_id' }, format: :json)
          expect(response).to have_http_status(:ok)
        end

        it 'fetches services by id' do
          get(:fetch_services, params: { ids: "#{service1.id},#{service2.id}", field_name: 'id' }, format: :json)
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
