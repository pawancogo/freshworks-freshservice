# frozen_string_literal: true
require 'spec_helper'
module ServiceBot
  module Channel
    module ServiceCatalog
      RSpec.describe ItemsController, type: :controller, v2_controller: true do
        routes { ServiceBot::Engine.routes }
        self.use_transactional_tests = true
        include ::Catalog::ItemHelper
        include ::ServiceBot::AuthHelper
        include ::ServiceBot::ServiceBotHelper

        @@before_all_run = false
        before do
          setup
          stub_private_api
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
          common_setup
        end
        def request_params
          { version: '_', format: :json }
        end
        def common_setup
          @@published = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          draft = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          @@category = create_service_category
          @@item_keys = ['service_item']
          @@published_item = create_service_item(@@category.id, visibility: (@@published))
          @@draft_item = create_service_item(@@category.id, visibility: draft)
          Account.current.features.virtual_agent.create
        end
        it 'show published catalog item' do
          get(:show, controller_params(id: @@published_item.id))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@item_keys).to(eq(response_data.keys))
          expect((response_data['service_item']['id'] == @@published_item.id)).to be_truthy
        end
        it 'show draft catalog item' do
          get(:show, controller_params(id: @@draft_item.id))
          assert_response(404)
          match_json(request_error_pattern(:item_not_found))
        end
        it 'show invalid catalog item' do
          get(:show, construct_params(id: 99999999))
          assert_response(404)
          match_json(request_error_pattern(:item_not_found))
        end
        it 'show item with field lookup' do
          item = create_service_item_with_lookup_fields(@@category.id, visibility: (@@published))
          get(:show, controller_params(id: item.id))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@item_keys).to(eq(response_data.keys))
          expect((response_data['service_item']['id'] == item.id)).to be_truthy
        end
        it 'show item with field dynamic section' do
          item = create_service_item_with_dynamic_section(@@category.id, visibility: (@@published))
          get(:show, controller_params(id: item.id))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@item_keys).to(eq(response_data.keys))
          expect((response_data['service_item']['id'] == item.id)).to be_truthy
        end
        it 'item show requester scope' do
          user = user_requester_scope
          set_run_as_user(user.email)
          get(:show, controller_params(id: @@published_item.id))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@item_keys).to(eq(response_data.keys))
          expect((response_data['service_item']['id'] == @@published_item.id)).to be_truthy
        end
        it 'no service catalog feature' do
          Account.current.features.service_catalog.destroy
          get(:show, controller_params(id: @@published_item.id))
          Account.current.features.service_catalog.create
          assert_response(403)
          base_error = RequestError.new(:require_feature, feature: 'ServiceCatalog')
          expect(base_error.message).to(eq((ErrorConstants::ERROR_MESSAGES[:require_feature] % { feature: 'ServiceCatalog' })))
          expect(base_error.code).to(eq('require_feature'))
        end

        describe '#view' do
          context 'when feature param part of SHOW_VIEWS' do
            it 'returns the feature view' do
              controller = ServiceBot::Channel::ServiceCatalog::ItemsController.new
              params = { feature: 'multiturn' }
              controller.params = ActionController::Parameters.new(params)
              result = controller.send(:view)
              expect(result).to eq(:multiturn)
            end
          end

          context 'when feature param not in SHOW_VIEWS' do
            it 'returns public view' do
              controller = ServiceBot::Channel::ServiceCatalog::ItemsController.new
              params = { feature: 'invalid_feature' }
              controller.params = ActionController::Parameters.new(params)
              result = controller.send(:view)
              expect(result).to eq(:public_api)
            end
          end
        end
      end
    end
  end
end
