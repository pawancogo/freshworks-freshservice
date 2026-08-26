# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  setup :activate_authlogic

  include RolesHelper
  include UsersHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper

  context 'tickets public API' do
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        @account.make_current
        allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_all_non_lookup_fields).and_return(true)
        allow_any_instance_of(Cmdb::ApplicationForm).to receive(:push_updated_fields).and_return(true)

        @ws1 = create_ws_with_ticket_field_mapping({primary: false})

        abilities = Helpdesk::Roles::ESM_CORE_ROLES[2][1]
        role_args = {
          name: "Agent Role #{Time.now.to_i}", default: false,
          privilege_list: abilities, role_type: Role::ROLE_TYPES[:data], modules_scope: Role.get_scopes(abilities)
        }
        role = RoleCreateService.new({role_params: role_args}).call
        @edit_tickets_role = role
      end
    end

    after(:all) do
      RoleDeleteService.new({role_obj: @edit_tickets_role}).call
    end

    before(:each) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end

    it 'should filter tickets from local workspace' do
      allow_any_instance_of(User).to receive(:set_api_name).and_return(nil)
      allow_any_instance_of(WorkspacePrivilege).to receive(:set_api_name).and_return(nil)
      @ws1.make_current
      number_field_name = (0...8).map { (65 + rand(26)).chr }.join.downcase
      number_field = create_custom_field(number_field_name, 'number', {workspace_id: @ws1.display_id})
      number_field.save
      Workspace.reset_current
      ws_info = {
        workspace_info: [
          {
            workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @edit_tickets_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      number = Faker::Number.number(digits: 3).to_i
      ticket = create_ticket({workspace_id: @ws1.display_id, responder_id: user.id, custom_field: {number_field.name => number}})
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:total_entries).and_return(1)

      RequestStore.store.delete(:field_type_map)
      RequestStore.store.delete(:field_info_map)
      @account.clear_ticket_fields_from_cache
      @account.clear_all_ticket_custom_fields
      Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @account.workspaces.each do |ws|
        ws.clear_ticket_fields_from_cache
        ws.clear_all_ticket_custom_fields
        key = MemcacheKeys.multi_key(:ws_ticket_fields, @account.id, ws.display_id)
        MemcacheKeys.delete_from_cache(key)
      end
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)

      query = "#{number_field.api_name}:#{number}".to_json
      get(:filter, controller_params(query: query, workspace_id: @ws1.display_id))

      parsed_response = JSON.parse(response.body)
      assert_response(200)
      expect((parsed_response.dig('tickets', 0, 'custom_fields') || {}).keys).to include(number_field.api_name)

      ticket.destroy
    end

    it 'should filter tickets using custom dropdown' do
      allow_any_instance_of(User).to receive(:set_api_name).and_return(nil)
      allow_any_instance_of(WorkspacePrivilege).to receive(:set_api_name).and_return(nil)
      @ws1.make_current
      dropdown_field_name = (0...8).map { (65 + rand(26)).chr }.join.downcase
      dropdown_field_ws1 = create_custom_field_dropdown(dropdown_field_name, %w(Red Blue), true, @ws1.display_id)
      dropdown_field_ws1.save
      Workspace.reset_current

      pws = Workspace.primary_workspace
      pws.make_current
      dropdown_field_pws = create_custom_field_dropdown(dropdown_field_name, %w(Yellow Green), true, pws.display_id)
      dropdown_field_pws.save
      Workspace.reset_current

      ws_info = {
        workspace_info: [
          {
            workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @edit_tickets_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
          }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')

      ticket = create_ticket({workspace_id: @ws1.display_id, responder_id: user.id, custom_field: {dropdown_field_ws1.name => 'Red'}})
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:total_entries).and_return(1)

      RequestStore.store.delete(:field_type_map)
      RequestStore.store.delete(:field_info_map)
      @account.clear_ticket_fields_from_cache
      @account.clear_all_ticket_custom_fields
      Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @account.workspaces.each do |ws|
        ws.clear_ticket_fields_from_cache
        ws.clear_all_ticket_custom_fields
        key = MemcacheKeys.multi_key(:ws_ticket_fields, @account.id, ws.display_id)
        MemcacheKeys.delete_from_cache(key)
      end
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)

      query = "#{dropdown_field_ws1.api_name}:'Red'".to_json
      get(:filter, controller_params(query: query, workspace_id: @ws1.display_id))

      parsed_response = JSON.parse(response.body)
      assert_response(200)
      expect(parsed_response.dig('tickets', 0, 'id')).to be_eql(ticket.display_id)

      ticket.destroy
    end
  end
end
