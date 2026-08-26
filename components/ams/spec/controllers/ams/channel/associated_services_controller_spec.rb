# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ams
  module Channel
    RSpec.describe AssociatedServicesController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }

      include JsonPattern
      include ChannelAuthHelper
      include ::Ticket::TicketsTestHelper
      include(::Itil::ChangeHelper)
      include Itam::AssociatedCisTestHelper

      before do
        Workspace.primary_workspace.make_current
        request.headers['Authorization'] = auth_token
      end

      describe '#index' do
        context 'for tickets' do
          before { @account.enable_itam_powered_from_device42! }
          after { @account.clear_itam_powered_from_device42! }

          context 'when ticket exists' do
            let(:ticket) { create_ticket }

            before do
              @user = add_test_agent(@account)
              create_itam_cmdb_requests([:business_services], ticket, count: 2)
              @response_body = generate_response(
                ticket.cmdb_requests.services,
                user_ids: [@user.id],
                department_ids: [],
                location_ids: []
              )
              stub_list_config_items_channel_api(@response_body)
            end

            it 'returns 200 with associated_services and meta when ticket exists and itam is enabled' do
              get :index, controller_params(
                { id: ticket.display_id, type: 'helpdesk_tickets' }
              )
              expect(response).to have_http_status(:ok)
              expect(parsed_response).to have_key('associated_services')
              expect(parsed_response).to have_key('meta')
              expect(parsed_response['meta']).to include('total_count', 'per_page', 'total_pages')
            end
          end

          context 'when ticket does not exist' do
            it 'returns 404' do
              get :index, controller_params(
                { id: 999_999, type: 'helpdesk_tickets' }
              )
              expect(response).to have_http_status(:not_found)
            end
          end
        end

        context 'for changes' do
          before { @account.enable_itam_powered_from_device42! }
          after { @account.clear_itam_powered_from_device42! }

          context 'when change exists' do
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

            it 'returns 200 with associated_services and meta when change exists and itam is enabled' do
              get :index, controller_params(
                { id: change_obj.display_id, type: 'itil_changes' }
              )
              expect(response).to have_http_status(:ok)
              expect(parsed_response).to have_key('associated_services')
              expect(parsed_response).to have_key('meta')
            end
          end

          context 'when change does not exist' do
            it 'returns 404' do
              get :index, controller_params(
                { id: 999_999, type: 'itil_changes' }
              )
              expect(response).to have_http_status(:not_found)
            end
          end
        end

        context 'when fetcher returns 404 (Device42 blank response)' do
          let(:ticket) { create_ticket }

          before do
            @account.enable_itam_powered_from_device42!
            create_itam_cmdb_requests([:business_services], ticket, count: 1)
            stub_list_config_items_channel_api({})
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'returns 404' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when AssociatedServicesFetcher returns 500' do
          let(:ticket) { create_ticket }

          before do
            @account.enable_itam_powered_from_device42!
            allow(Ams::AssociatedServicesFetcher).to receive(:new).and_wrap_original do |method, **kwargs|
              instance = method.call(**kwargs)
              allow(instance).to receive(:call).and_return(
                Ams::AssociatedServicesFetcher::Result.new(payload: nil, status: 500)
              )
              instance
            end
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'returns 500 with base_error message for tickets' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )

            expect(response).to have_http_status(:internal_server_error)
            expect(parsed_response).to include('message')
            expected_message = BaseError.new(
              :internal_error,
              { prepend_msg: 'Failed to fetch associated services from Device42. ' }
            ).message
            expect(parsed_response['message']).to eq(expected_message)
          end

          context 'for changes' do
            let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
            let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

            it 'returns 500 with base_error message' do
              get :index, controller_params(
                { id: change_obj.display_id, type: 'itil_changes' }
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
        end

        context 'with pagination params' do
          let(:ticket) { create_ticket }

          before do
            @account.enable_itam_powered_from_device42!
            @user = add_test_agent(@account)
            create_itam_cmdb_requests([:business_services], ticket, count: 2)
            @response_body = generate_response(
              ticket.cmdb_requests.services,
              user_ids: [@user.id],
              department_ids: [],
              location_ids: []
            )
            stub_list_config_items_channel_api(@response_body)
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'returns 200 with meta reflecting page and per_page' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets', page: 1, per_page: 10 }
            )
            expect(response).to have_http_status(:ok)
            expect(parsed_response['meta']['per_page']).to eq(10)
            expect(parsed_response['meta']).to include('total_count', 'total_pages')
          end
        end

        context 'response structure for 200' do
          let(:ticket) { create_ticket }

          before do
            @account.enable_itam_powered_from_device42!
            @user = add_test_agent(@account)
            create_itam_cmdb_requests([:business_services], ticket, count: 1)
            @response_body = generate_response(
              ticket.cmdb_requests.services,
              user_ids: [@user.id],
              department_ids: [],
              location_ids: []
            )
            stub_list_config_items_channel_api(@response_body)
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'returns JSON with associated_services array and meta' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('associated_services')
            expect(parsed_response['associated_services']).to be_an(Array)
            expect(parsed_response['meta']).to include('total_count', 'per_page', 'total_pages')
            expect(parsed_response['associated_services']).not_to be_empty
            expect(parsed_response['associated_services'].first).to include(
              'itam_cmdb_request_id', 'item_id', 'item_name', 'added_by', 'created_at', 'updated_at'
            )
          end
        end

        context 'Device42 JWT payload uses system user (name + last_name)' do
          let(:ticket) { create_ticket }

          before do
            @account.enable_itam_powered_from_device42!
            @user = add_test_agent(@account)
            create_itam_cmdb_requests([:business_services], ticket, count: 1)
            @response_body = generate_response(
              ticket.cmdb_requests.services,
              user_ids: [@user.id],
              department_ids: [],
              location_ids: []
            )
            stub_list_config_items_channel_api(@response_body)
            @jwt_claims = nil
            allow(Itam::AuthGateway::Device42Core::JwtHelper).to receive(:generate_jwt).and_wrap_original do |m, **kwargs|
              token = m.call(**kwargs)
              @jwt_claims = JWT.decode(token, kwargs[:secret]).first
              token
            end
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'includes user_id, user_name from name and last_name columns, and user_type System' do
            system_user = @account.system_user_from_cache
            skip 'system user missing' if system_user.blank?

            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )

            expect(response).to have_http_status(:ok)
            expect(@jwt_claims).to be_present
            expect(@jwt_claims['user_id']).to eq(system_user.id.to_s)
            expected_name = [system_user.read_attribute(:name), system_user.read_attribute(:last_name)].compact.join(' ')
            expect(@jwt_claims['user_name']).to eq(expected_name)
            expect(@jwt_claims['user_type']).to eq('System')
          end
        end

        context 'when config-items API returns production-like business_services JSON' do
          let(:ticket) { create_ticket }

          # Mirrors ITAM/Device42-style body as logged in prod (top-level "business_services").
          let(:d42_config_items_body) do
            {
              'errors' => [],
              'business_services' => [
                {
                  'businessapp_id' => 35,
                  'name' => 'shm_test_4',
                  'created' => '2026-04-06T14:48:38.914924Z',
                  'last_changed' => '2026-04-06T14:48:38.914938Z',
                  'description' => '',
                  'impact' => 'low',
                  'health_status' => 50,
                  'workspace_id' => 2,
                  'user_id' => nil,
                  'department_id' => nil,
                  'location_id' => nil,
                  'agent_id' => nil,
                  'group_id' => nil,
                  'custom_fields' => [],
                  'tags' => []
                }
              ]
            }
          end

          before do
            @account.enable_itam_powered_from_device42!
            create_itam_cmdb_requests([:business_services], ticket, count: 1, item_id_from: 35)
            stub_list_config_items_channel_api(d42_config_items_body)
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'returns 200 and renders associated_services without error (localizes failures with backtrace)' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )

            expect(response).to have_http_status(:ok), -> { "body=#{response.body}" }
            expect(parsed_response).to include('associated_services', 'meta')
            expect(parsed_response['associated_services'].size).to eq(1)
            expect(parsed_response['associated_services'].first['item_id']).to eq(35)
            # Request#item_name reads RequestStore cache; with top-level "business_services" the cache
            # merge may not populate names the same way as "businessapps" — document actual behavior:
            expect(parsed_response['associated_services'].first['item_name']).to eq('shm_test_4')
          end
        end

        context 'when itam_powered_from_device42 is disabled' do
          let(:ticket) { create_ticket }

          it 'returns 404 for tickets' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'helpdesk_tickets' }
            )
            expect(response).to have_http_status(:not_found)
          end
        end

        context 'when type is invalid' do
          let(:ticket) { create_ticket }

          before { @account.enable_itam_powered_from_device42! }
          after { @account.clear_itam_powered_from_device42! }

          it 'returns 404' do
            get :index, controller_params(
              { id: ticket.display_id, type: 'invalid_type' }
            )
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      describe '#set_current_user' do
        let(:system_user) { @account.system_user_from_cache }

        before { @account.enable_itam_powered_from_device42! }
        after { @account.clear_itam_powered_from_device42! }

        it 'makes the account system user current' do
          skip 'system user missing' if system_user.blank?

          expect(controller).to receive(:current_account).and_return(@account)
          expect(@account).to receive(:system_user_from_cache).and_return(system_user)
          expect(system_user).to receive(:make_current).and_call_original

          controller.send(:set_current_user)

          expect(User.current).to eq(system_user)
        end
      end

      describe '#load_archive_supported_actions' do
        it 'returns [:index]' do
          expect(controller.send(:load_archive_supported_actions)).to eq([:index])
        end
      end

      describe '#set_module_id_from_param' do
        before { @account.enable_itam_powered_from_device42! }

        after { @account.clear_itam_powered_from_device42! }

        it 'assigns ticket_id from id when type is helpdesk_tickets' do
          controller.params = ActionController::Parameters.new(type: 'helpdesk_tickets', id: '42')

          controller.send(:set_module_id_from_param)

          expect(controller.params[:ticket_id]).to eq('42')
        end

        it 'assigns change_id from id when type is itil_changes' do
          controller.params = ActionController::Parameters.new(type: 'itil_changes', id: '99')

          controller.send(:set_module_id_from_param)

          expect(controller.params[:change_id]).to eq('99')
        end

        it 'renders 404 when type is in PARENT_MAPPING but not supported' do
          controller.params = ActionController::Parameters.new(type: 'itil_problems', id: '1')

          expect(controller).to receive('log_and_render_404')

          controller.send(:set_module_id_from_param)
        end
      end

      def create_change_window(params = {})
        change_event = create_change_event(params)
        change_window = FactoryBot.build(:itil_change_window, default_change_window_params(params, change_event))
        change_window.save
        change_window
      end

      def default_change_window_params(params, change_event)
        {
          name: Faker::Lorem.words(number: 10).join(' '),
          description: Faker::Lorem.paragraph,
          start_time: params[:start_time] || Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'),
          end_time: params[:end_time] || (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
          account_id: @account.id,
          change_event_id: params[:change_event_id] || change_event.id,
          last_updated_by: params[:last_updated_by] || @account.users.first.id,
          user_list: params[:user_list],
          workspace_id: params[:workspace_id],
          status_page_ref_id: params[:status_page_ref_id],
          alert_suppression: params[:alert_suppression]
        }
      end

      def create_change_event(params = {})
        change_event = FactoryBot.build(:itil_change_event,
          account_id: @account.id,
          event_type: Itil::ChangeEvent::EVENT_TYPES[params[:type]] || Itil::ChangeEvent::EVENT_TYPES[:maintenance_window],
          additional_info: params[:additional_info],
          reminder_info: params[:reminder_info] || { meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph } },
          criteria: params[:change_event] ? params[:change_event][:criteria] : nil)
        change_event.save
        change_event
      end
    end
  end
end
