# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe UsersController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include GroupsTestHelper
      include UsersTestHelper
      before do
        setup
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      end
      it "filter users with blank params" do
        get(:index, construct_params(:ids => ""))
        response_data = JSON.parse(response.body)
        assert_response(400)
        expect("blank_user_ids").to(eq(response_data["code"]))
      end
      it "filter users with valid params" do
        users = @account.all_users
        expected_keys = ["email", "group_ids", "agent", "product_user_id", "mobile", "name", "phone", "deleted"]
        get(:index, construct_params(:ids => users.ids.join(",")))
        response_data = JSON.parse(response.body)["users"]
        assert_response(200)
        expect(response_data.size).to(eq(users.size))
        expect(response_data.first.keys.sort).to(eq(expected_keys.sort))
      end
      it "filter users with deleted user" do
        test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        test_user.forget(:agent => true)
        get(:index, construct_params(:ids => test_user.id.to_s))
        response_data = JSON.parse(response.body)["users"]
        assert_response(200)
        expect(test_user.id).to(eq(response_data.first["product_user_id"]))
        expect(true).to(eq(response_data.first["deleted"]))
      end
      it 'star action when filter is not stared' do
        user_id = @account.users.first.id
        filter_id = Faker::Number.number(digits: 2)
        put(:filter_preferences, params: construct_params(id: user_id, filter_type: 'alert', filter_id: filter_id, filter_action: 'star')[:params])
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(response_data['starred_alert_filters']).to(include(filter_id))
      end
      it 'star action when filter is stared' do
        user_id = @account.users.first.id
        filter_id = Faker::Number.number(digits: 2)
        allow_any_instance_of(User).to receive(:starred_alert_filters).and_return([filter_id])
        put(:filter_preferences, params: construct_params(id: user_id, filter_type: 'alert', filter_id: filter_id, filter_action: 'star')[:params])
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(response_data['starred_alert_filters']).to(include(filter_id))
      end
      it 'unstar action when filter is not stared' do
        user_id = @account.users.first.id
        filter_id = Faker::Number.number(digits: 2)
        put(:filter_preferences, params: construct_params(id: user_id, filter_type: 'alert', filter_id: filter_id, filter_action: 'unstar')[:params])
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(response_data['starred_alert_filters']).not_to(include(filter_id))
      end
      it 'unstar action when filter is stared' do
        user_id = @account.users.first.id
        filter_id = Faker::Number.number(digits: 2)
        allow_any_instance_of(User).to receive(:starred_alert_filters).and_return([filter_id])
        put(:filter_preferences, params: construct_params(id: user_id, filter_type: 'alert', filter_id: filter_id, filter_action: 'unstar')[:params])
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(response_data['starred_alert_filters']).not_to(include(filter_id))
      end
      it 'invalid action' do
        user_id = @account.users.first.id
        filter_id = Faker::Number.number(digits: 2)
        put(:filter_preferences, params: construct_params(id: user_id, filter_type: 'alert', filter_id: filter_id, filter_action: 'invalid')[:params])
        JSON.parse(response.body)
        assert_response(200)
      end

      describe '#query' do
        it 'returns list of active internal users' do
          expected_user_keys = %w[id email agent mobile name phone deleted]
          users = @account.all_users
          post :query, params: { user: { emails: users.map(&:email) } }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['users'].size).to eq(users.visible.size)
          expect(parsed_response['users'].first.keys).to match_array(expected_user_keys)
        end

        it 'returns error when no emails' do
          post :query, params: { user: { emails: [] } }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['users'].size).to be_zero
        end

        it 'returns error when emails exceed limit' do
          post :query, params: { user: { emails: Array.new(101) { Faker::Internet.email } } }, format: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('emails', :too_long,
            { element_type: 'emails', max_count: ApiConstants::MAX_BULK_ITEMS, current_count: 101 })])
        end

        it 'returns error if emails is nil' do
          post :query, params: { user: { emails: nil } }, format: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('emails', :invalid_field)])
        end
      end

      describe '#Employee Journeys Cases' do
        let(:expected_keys) { %w[active address agent_group_ids avatar_url created_at custom_fields deleted department_ids department_names description email external_id first_name forgotten helpdesk_agent id is_admin job_title language last_name location_id location_name mobile name phone reporting_manager reporting_manager_id requester_group_ids secondary_emails time_format time_zone updated_at user_role vip_user workspace_ids] }
        let(:users) { Account.current.all_users }
        let(:emails) { [users.first.email, users.last.email] }

        def create_guest_user(email, journey_request_id)
          user = User.new(
            account_id: Account.current.id,
            name: email.split('@').first,
            phone: ContactConstants::DEFAULT_PHONE_NUMBER,
            user_role: User::USER_TYPE_CODE[:guest_user],
            jrny_guest_user_info: { email: email, journey_request_id: journey_request_id }
          )
          user.save
          user
        end

        context '#ids cases' do
          let(:guest_email) { Faker::Internet.email }
          let(:guest_user_id) { create_guest_user(guest_email, Faker::Number.number(digits: 3)).id }

          it '#v2_index should return list of users when ids are present' do
            get(:v2_index, params: controller_params(ids: "#{users.first.id}, #{users.last.id}")[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(2)
            expect(parsed_response['users'].first.keys).to match_array(expected_keys)
            expect(parsed_response['users'].first['id']).to eq(users.first.id)
            expect(parsed_response['users'].second['id']).to eq(users.last.id)
          end

          it '#v2_index returns empty users when ids do not match any user' do
            non_existent_id = User.maximum(:id).to_i + 99_999
            get(:v2_index, params: controller_params(ids: non_existent_id.to_s)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users']).to eq([])
          end

          it '#v2_index type is system user and limit as 1 should return list of system users' do
            get(:v2_index, params: controller_params(type: User::USER_TYPE_CODE[:system_user], limit: 1)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].first['user_role']).to eq(User::USER_TYPE_CODE[:system_user])
          end

          it '#v2_index type is not system user should return error' do
            get(:v2_index, params: controller_params(type: 0)[:params])
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['message']).to eq('invalid_filter_params')
            expect(parsed_response['code']).to eq('invalid_filter_params')
          end

          it '#v2_index type is system user and invalid limit  should return error' do
            get(:v2_index, params: controller_params(type: User::USER_TYPE_CODE[:system_user], limit: 0)[:params])
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['message']).to eq('invalid_filter_params')
            expect(parsed_response['code']).to eq('invalid_filter_params')
          end

          it '#v2_index type is system user and no system users' do
            allow_any_instance_of(Account).to receive(:all_users_including_guest).and_return(User.none) # Simulate no users found
            get(:v2_index, params: controller_params(type: User::USER_TYPE_CODE[:system_user], limit: 1)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(0)
          end

          it '#v2_index with include delegation and no matching ids skips preload (blank items)' do
            non_existent_id = User.maximum(:id).to_i + 99_999
            get(:v2_index, params: controller_params(ids: non_existent_id.to_s, include: 'delegation')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users']).to eq([])
          end

          it '#v2_index should return list of users when include_guest_user is passed' do
            get(:v2_index, params: controller_params(ids: "#{guest_user_id}", include_guest_user: 'true')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(1)
            expect(parsed_response['users'].first.keys).to match_array(expected_keys)
            expect(parsed_response['users'].first['id']).to eq(guest_user_id)
            expect(parsed_response['users'].first['email']).to eq(guest_email)
          end

          it '#v2_index handles nil jrny_guest_user_info safely' do
            user = User.create!(
              account_id: @account.id,
              name: Faker::Name.name,
              phone: ContactConstants::DEFAULT_PHONE_NUMBER,
              user_role: User::USER_TYPE_CODE[:guest_user]
            )
            user.forget(agent: true)
            expect(user.jrny_guest_user_info).to be_nil

            get(:v2_index, params: controller_params(ids: user.id.to_s, include_guest_user: 'true')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].first['id']).to eq(user.id)
            expect(parsed_response['users'].first['email']).to eq(user.email)
          end
        end

        context '#emails cases' do
          it '#v2_index should return list of users when emails are present' do
            get(:v2_index, params: controller_params(emails: "#{users.first.email}, #{users.last.email}")[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(2)
            expect(parsed_response['users'].first.keys).to match_array(expected_keys)
            expect(parsed_response['users'].pluck('email')).to match_array(emails)
          end

          it '#v2_index preloads delegation when fetching users by email (Array collection) delegation should not included to result' do
            delegator = add_test_agent(@account)
            delegatee = add_test_agent(@account)
            delegator.create_delegation(
              user_id: delegator.id,
              delegatee_id: delegatee.id,
              start_date: 1.day.from_now,
              end_date: 7.days.from_now,
              notes: 'Test delegation'
            )

            get(:v2_index, params: controller_params(emails: delegator.email, include: 'delegation')[:params])
            expect(response).to have_http_status(:ok)
            user_payload = parsed_response['users'].first
            expect(user_payload['email']).to eq(delegator.email)
            expect(user_payload['delegation']).to be_nil
          end
        end

        context '#basic_view' do
          let(:basic_view_expected_keys) { %w[id name email avatar_url] }
          let(:basic_view_with_delegation_keys) { %w[id name email avatar_url delegation] }

          it '#v2_index with basic_view=true returns only basic fields when ids are present' do
            get(:v2_index, params: controller_params(ids: "#{users.first.id}, #{users.last.id}", basic_view: 'true')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(2)
            parsed_response['users'].each do |user_payload|
              expect(user_payload.keys).to match_array(basic_view_expected_keys)
              expect(user_payload['id']).to be_present
              expect(user_payload['name']).to be_present
              expect(user_payload).to have_key('email')
              expect(user_payload).to have_key('avatar_url')
            end
            expect(parsed_response['users'].first['id']).to eq(users.first.id)
            expect(parsed_response['users'].second['id']).to eq(users.last.id)
          end

          it '#v2_index with basic_view=true returns only basic fields when emails are present' do
            get(:v2_index, params: controller_params(emails: "#{users.first.email}, #{users.last.email}", basic_view: 'true')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].size).to eq(2)
            parsed_response['users'].each do |user_payload|
              expect(user_payload.keys).to match_array(basic_view_expected_keys)
            end
            expect(parsed_response['users'].pluck('email')).to match_array(emails)
          end

          it '#v2_index with basic_view=true includes delegation when user has delegation and include delegation' do
            delegator = add_test_agent(@account)
            delegatee = add_test_agent(@account)
            delegator.create_delegation(
              user_id: delegator.id,
              delegatee_id: delegatee.id,
              start_date: 1.day.from_now,
              end_date: 7.days.from_now,
              notes: 'Basic view delegation'
            )

            get(:v2_index, params: controller_params(ids: delegator.id.to_s, basic_view: 'true', include: 'delegation')[:params])
            expect(response).to have_http_status(:ok)
            user_payload = parsed_response['users'].first
            expect(user_payload.keys).to match_array(basic_view_with_delegation_keys)
            expect(user_payload['delegation']).to be_present
            expect(user_payload['delegation']).to include('start_date', 'end_date', 'notes', 'delegatee')
            expect(user_payload['delegation']['delegatee']['id']).to eq(delegatee.id)
          end

          it '#v2_index with basic_view=true sets delegation to blank when user has no delegation and include delegation' do
            get(:v2_index, params: controller_params(ids: users.first.id.to_s, basic_view: 'true', include: 'delegation')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].first['delegation']).to be_blank
          end

          it '#v2_index without basic_view returns full employee_journey_internal keys' do
            get(:v2_index, params: controller_params(ids: users.first.id.to_s)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users'].first.keys).to match_array(expected_keys)
            expect(parsed_response['users'].first.keys).not_to match_array(basic_view_expected_keys)
          end

          it '#v2_index with basic_view=true returns empty users when ids do not match any user' do
            non_existent_id = User.maximum(:id).to_i + 99_999
            get(:v2_index, params: controller_params(ids: non_existent_id.to_s, basic_view: 'true')[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['users']).to eq([])
          end
        end

        context '#ids and #emails both are not passed' do
          it '#v2_index should return 400' do
            get :v2_index, format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('invalid_filter_params').to(eq(response_data['code']))
          end
        end

        context '#Show cases' do
          let(:ws_prv_expected_keys) { %w[active address agent_group_ids avatar_url created_at custom_fields deleted department_ids department_names description email external_id first_name forgotten helpdesk_agent id is_admin job_title language last_name location_id location_name mobile name phone reporting_manager reporting_manager_id requester_group_ids secondary_emails time_format time_zone updated_at user_role vip_user workspace_ids workspace_privileges] }
          let(:user_ws_ids) { users.first.workspace_ids }

          it '#Show should return particualr user' do
            get(:show, params: controller_params(id: users.first.id)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            expect(parsed_response['user'].keys).to match_array(expected_keys)
            expect(parsed_response['user']['id']).to eq(users.first.id)
            expect(parsed_response['user']['workspace_ids']).to eq(user_ws_ids)
          end

          it '#Show should return particualr user and ws_prv in response if include_ws_privileges is true' do
            get(:show, params: controller_params(id: users.first.id, include: "['workspace_privileges']")[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            expect(parsed_response['user'].keys).to match_array(ws_prv_expected_keys)
            expect(parsed_response['user']['id']).to eq(users.first.id)
            expect(parsed_response['user']['workspace_ids']).to eq(user_ws_ids)
            expect(parsed_response['user']).to include('workspace_privileges')
          end

          it 'Get workspace privilages for user' do
            primary_workspace = Workspace.primary_workspace
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_journey_requests manage_tickets])
            ws_info = {
              role: test_role.id,
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            workspace_privileges = user.jrny_workspace_privileges
            expect(workspace_privileges.second[:scps].first[:prv]).to(eql(%w[view_journey_requests]))
            expect(workspace_privileges.second[:ws_id]).to(eql(primary_workspace.display_id))
            expect(workspace_privileges.second[:scps].first[:id]).to(eql(User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk]))
          end

          it 'Get workspace privilages for user with groups' do
            primary_workspace = Workspace.primary_workspace
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_journey_requests manage_tickets])
            ws_info = {
              role: test_role.id,
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
              ]
            }
            scoped_abilities = {
              1 => { 0 => [:manage_tickets, :manage_solutions], 1 => [], 2 => [], 3 => [:manage_tickets, :manage_solutions] },
              2 => { 0 => [:manage_tickets, :manage_solutions], 1 => [], 2 => [ :view_journey_requests, :edit_journey_requests, :cancel_journey_requests, :delete_journey_requests, :manage_tickets ], 3 => [ :view_journey_requests, :edit_journey_requests, :cancel_journey_requests ] }
            }
            privilege_groups_from_cache_esm = { view_journey_requests: { 2 => [57353, 57354] }, edit_journey_requests: { 2 => [57355] }, cancel_journey_requests: { 2 => [57356, 57357] }, delete_journey_requests: {} }
            user = add_test_esm_agent(@account, ws_info)
            allow_any_instance_of(User).to receive(:scoped_abilities).and_return(scoped_abilities)
            allow_any_instance_of(User).to receive(:privilege_groups_from_cache_esm).and_return(privilege_groups_from_cache_esm)
            workspace_privileges = user.jrny_workspace_privileges(false)
            expect(workspace_privileges.second[:scps].first[:prv]).to(eql(%w[view_journey_requests edit_journey_requests cancel_journey_requests delete_journey_requests]))
            expect(workspace_privileges.second[:ws_id]).to(eql(primary_workspace.display_id))
            expect(workspace_privileges.second[:scps].first[:id]).to(eql(User::SCOPE_MAPPING_BY_TOKEN_SYM[:specified_groups]))
          end
        end
      end
    end
  end
end
