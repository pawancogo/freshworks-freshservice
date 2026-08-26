# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper')

module Ams
  module Channel
    RSpec.describe MaintenanceWindowAssociatedServicesController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }

      include JsonPattern
      include ChannelAuthHelper
      include ::Itil::ChangeHelper
      include Change::ChangeWindowsTestHelper
      include Itam::AssociatedCisTestHelper

      before do
        Workspace.primary_workspace.make_current
        request.headers['Authorization'] = auth_token
      end

      describe '#index' do
        before { @account.enable_itam_powered_from_device42! }
        after { @account.clear_itam_powered_from_device42! }

        context 'when maintenance window has changes with services' do
          let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
          let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

          before do
            @user = add_test_agent(@account)
            create_itam_cmdb_requests([:business_services], change_obj, count: 2)
            @response_body = generate_response(
              change_obj.cmdb_requests.services,
              user_ids: [@user.id],
              department_ids: [],
              location_ids: []
            )
            stub_list_config_items_channel_api(@response_body)
          end

          it 'returns 200 with associated_services, meta, change_id, and change_display_id' do
            get :index, controller_params(
              { id: maintenance_window.id }
            )
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('associated_services')
            expect(parsed_response).to have_key('meta')
            expect(parsed_response['meta']).to include('total_count', 'per_page', 'total_pages')
            expect(parsed_response['associated_services']).not_to be_empty
            first = parsed_response['associated_services'].first
            expect(first).to include('change_id' => change_obj.id, 'change_display_id' => change_obj.display_id)
          end
        end

        context 'when maintenance window does not exist' do
          it 'returns 404' do
            get :index, controller_params(
              { id: 999_999_999 }
            )
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when maintenance window has no changes' do
          let(:empty_window) { create_change_window({ type: :maintenance_window }) }

          it 'returns 404' do
            get :index, controller_params(
              { id: empty_window.id }
            )
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when Device42 response is blank' do
          let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
          let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

          before do
            create_itam_cmdb_requests([:business_services], change_obj, count: 1)
            stub_list_config_items_channel_api({})
          end

          it 'returns 404' do
            get :index, controller_params(
              { id: maintenance_window.id }
            )
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when fetcher returns 500' do
          let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
          let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

          before do
            create_itam_cmdb_requests([:business_services], change_obj, count: 1)
            allow(Ams::MaintenanceWindows::AssociatedServicesFetcher).to receive(:new).and_wrap_original do |method, **kwargs|
              instance = method.call(**kwargs)
              allow(instance).to receive(:call).and_return(
                Ams::BaseAssociatedServicesFetcher::Result.new(payload: nil, status: 500)
              )
              instance
            end
          end

          it 'returns 500 with base_error message' do
            get :index, controller_params(
              { id: maintenance_window.id }
            )
            expect(response).to have_http_status(:internal_server_error)
            expect(parsed_response).to include('message')
            expected_message = BaseError.new(
              :internal_error,
              { prepend_msg: 'Failed to fetch associated services from Device42. ' }
            ).message
            expect(parsed_response['message']).to eq(expected_message)
          end
        end

        context 'with pagination' do
          let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
          let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

          before do
            @user = add_test_agent(@account)
            create_itam_cmdb_requests([:business_services], change_obj, count: 2)
            @response_body = generate_response(
              change_obj.cmdb_requests.services,
              user_ids: [@user.id],
              department_ids: [],
              location_ids: []
            )
            stub_list_config_items_channel_api(@response_body)
          end

          it 'returns 200 with meta reflecting per_page' do
            get :index, controller_params(
              { id: maintenance_window.id, page: 1, per_page: 10 }
            )
            expect(response).to have_http_status(:ok)
            expect(parsed_response['meta']['per_page']).to eq(10)
            expect(parsed_response['meta']).to include('total_count', 'total_pages')
          end
        end
      end

      context 'when itam_powered_from_device42 is disabled' do
        let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
        let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

        it 'returns 404' do
          get :index, controller_params(
            { id: maintenance_window.id }
          )
          expect(response).to have_http_status(:not_found)
        end
      end

    end
  end
end
