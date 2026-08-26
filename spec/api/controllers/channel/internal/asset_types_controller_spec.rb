# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe AssetTypesController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#asset_types' do
        let(:expected_keys) { %w[id name parent_asset_type_id visible description created_at updated_at] }
        let(:ci_type_id) { Account.current.ci_types.visible.first.id }
        let(:ci_type_ids) { Account.current.ci_types.visible.limit(2).map(&:id) }

        context '#show' do
          it 'returns asset type when valid id is passed' do
            get(:show, params: controller_params(id: ci_type_id)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            expect(parsed_response['asset_type'].keys).to match_array(expected_keys)
            expect(parsed_response['asset_type']['id']).to eq(ci_type_id)
          end

          it 'returns 404 when invalid id is passed' do
            get(:show, params: controller_params(id: Faker::Number.number(digits: 12))[:params], format: :json)
            assert_response(404)
          end

          it 'returns 404 when disabled ci type id is passed' do
            disabled_ci_type = Account.current.ci_types.visible.first
            original_disabled_state = disabled_ci_type.disabled
            disabled_ci_type.update(disabled: true)
            Cmdb::CiType.clear_from_cache
            get(:show, params: controller_params(id: disabled_ci_type.id)[:params], format: :json)
            assert_response(404)
            disabled_ci_type.update(disabled: original_disabled_state)
            Cmdb::CiType.clear_from_cache
          end

          it 'calls load_object and sets @item' do
            ci_type = Account.current.ci_types.visible.first
            get(:show, params: controller_params(id: ci_type.id)[:params], format: :json)
            expect(assigns(:item)).to eq(ci_type)
          end

          # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
          it 'calls log_and_render_404 when @item is nil' do
            allow(controller).to receive(:log_and_render_404).and_call_original
            get(:show, params: controller_params(id: 999999)[:params], format: :json)
            expect(controller).to have_received(:log_and_render_404)
          end
          # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
        end

        context '#index' do
          it 'returns multiple asset types when valid ids are passed' do
            get(:index, params: controller_params(ids: ci_type_ids.join(','))[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types'].size).to eq(ci_type_ids.count)
            response_keys = parsed_response['asset_types'].first.keys
            expect(response_keys).to match_array(expected_keys)
            expect(parsed_response['asset_types'].map { |at| at['id'] }).to match_array(ci_type_ids)
          end

          it 'returns empty array when ids parameter is missing' do
            get(:index, params: controller_params[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types']).to eq([])
          end

          it 'returns empty array when empty ids are passed' do
            get(:index, params: controller_params(ids: '')[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types']).to eq([])
          end

          it 'returns only valid asset types when mix of valid and invalid ids are passed' do
            invalid_id = Faker::Number.number(digits: 12)
            get(:index, params: controller_params(ids: "#{ci_type_ids.first},#{invalid_id}")[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types'].size).to eq(1)
            expect(parsed_response['asset_types'].first['id']).to eq(ci_type_ids.first)
          end

          it 'filters out disabled ci types' do
            # Use a CI type that's not in ci_type_ids to avoid conflicts
            available_ci_types = Account.current.ci_types.visible.where.not(id: ci_type_ids)
            disabled_ci_type = available_ci_types.first || Account.current.ci_types.visible.first
            original_disabled_state = disabled_ci_type.disabled
            disabled_ci_type.update(disabled: true)
            Cmdb::CiType.clear_from_cache
            get(:index, params: controller_params(ids: "#{ci_type_ids.first},#{disabled_ci_type.id}")[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types'].size).to eq(1)
            expect(parsed_response['asset_types'].first['id']).to eq(ci_type_ids.first)
            disabled_ci_type.update(disabled: original_disabled_state)
            Cmdb::CiType.clear_from_cache
          end

          it 'calls validate_filter_params with ids parameter' do
            allow(controller).to receive(:validate_filter_params).and_call_original
            get(:index, params: controller_params(ids: ci_type_ids.join(','))[:params], format: :json)
            expect(controller).to have_received(:validate_filter_params)
          end

          it 'handles fetch_by_ids with comma-separated ids' do
            ids_string = ci_type_ids.join(',')
            get(:index, params: controller_params(ids: ids_string)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types'].size).to eq(ci_type_ids.count)
          end

          it 'handles fetch_by_ids when find_from_cache returns nil' do
            allow(Cmdb::CiType).to receive(:find_from_cache).and_return(nil)
            get(:index, params: controller_params(ids: '999999,999998')[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['asset_types']).to eq([])
          end
        end
      end
    end
  end
end
