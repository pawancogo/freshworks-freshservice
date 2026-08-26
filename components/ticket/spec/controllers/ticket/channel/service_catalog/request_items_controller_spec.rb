require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket
  module Channel
    module ServiceCatalog
      RSpec.describe RequestItemsController, type: :controller, v2_controller: true do
        routes { Helpkit::Application.routes }
        include ::Catalog::ItemHelper
        include ::ServiceBot::AuthHelper
        include ::ServiceBot::ServiceBotHelper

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
          @@category = create_service_category
          @@item = create_service_item(@@category.id)
          @@item_with_dynamic_fields = create_service_item_with_dynamic_section(@@category.id)
          @@keys = %w(domain service_request)
        end

        def custom_fields_hash
          { custom_fields: get_ds_req_item_data_param(@@item_with_dynamic_fields.fields.first) }
        end

        def invalid_field_hash
          { custom_fields: get_ds_req_item_data_param(@@item_with_dynamic_fields.fields.first).merge(Fake_field_name: -1) }
        end

        it 'creates service request' do
          user = agent_with_manage_ticket_privilege
          set_run_as_user(user.email)
          post(:create, construct_params(id: @@item.display_id, email: user.email))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@keys).to eq(response_data.keys)
          expect(user.email).to eq(response_data['service_request']['requester']['email'])
        end

        it 'creates service request requester user scope' do
          user = user_requester_scope
          Account.current.features.virtual_agent.create
          set_run_as_user(user.email)
          post(:create, construct_params(id: @@item.display_id, email: user.email))
          Account.current.features.virtual_agent.destroy
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@keys).to eq(response_data.keys)
          expect(user.email).to eq(response_data['service_request']['requester']['email'])
        end

        it 'checks requester email absence' do
          user = user_requester_scope
          set_run_as_user(user.email)
          post(:create, construct_params(id: @@item.display_id))
          assert_response(400)
          match_json([bad_request_error_pattern('email', :missing_field)])
        end

        it 'checks invalid id' do
          user = user_requester_scope
          set_run_as_user(user.email)
          post(:create, construct_params(id: -1, email: user.id))
          assert_response(404)
        end

        it 'creates service request with dynamic fields' do
          user = agent_with_manage_ticket_privilege
          params = { id: @@item_with_dynamic_fields.display_id, email: user.email }.merge(custom_fields_hash)
          post(:create, construct_params(params))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(@@keys).to eq(response_data.keys)
          expect(user.email).to eq(response_data['service_request']['requester']['email'])
        end

        it 'checks invalid field' do
          user = agent_with_manage_ticket_privilege
          params = { id: @@item_with_dynamic_fields.display_id, email: user.email }.merge(invalid_field_hash)
          post(:create, construct_params(params))
          assert_response(400)
          match_json([bad_request_error_pattern('Fake_field_name_1', :invalid_field)])
        end

        it 'checks field type required absence' do
          user = agent_with_manage_ticket_privilege
          params = { id: @@item_with_dynamic_fields.display_id, email: user.email }
          post(:create, construct_params(params))
          assert_response(400)
        end
      end
    end
  end
end
