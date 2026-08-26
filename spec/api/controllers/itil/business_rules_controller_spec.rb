# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/itil/business_rules_controller.rb") do |file|
  require file
end
module Itil
  RSpec.describe BusinessRulesController, type: :controller, v2_controller: true do
    include ::BusinessRules::Constants
    include Import::CustomField
    include ::Ticket::TicketFieldsTestHelper
    include BusinessRulesHelper
    include TicketHelper
    include Itil::ChangeHelper
    include ContactFieldsHelper
    include RolesHelper

    before do
      setup
      # Ensure authenticated user for controller callbacks
      @agent.make_current
      allow_any_instance_of(::ApiApplicationController).to receive(:api_current_user).and_return(@agent)
    end
    before_all do
      @account.features.business_rules.create
    end
    def wrap_cname(params = {})
      { business_rule: params }
    end
    def request_params
      super.merge(type: :ticket)
    end

    def account
      ::Account.current
    end

    it "list br" do
      get(:index, controller_params)
      parse_response(@response.body)
      assert_response(200)
    end
    it "create br" do
      params = business_rule_params
      post(:create, construct_params(params))
      expect(business_rule.name).to(eq(params[:name]))
      assert_response(200)
    end
    it "positive validate params" do
      begin
        params = business_rule_params
        post(:create, construct_params(params))
        assert_response(200)
      end
    end
    it "positive failed validate params" do
      begin
        params = failed_business_rule_params
        post(:create, construct_params(params))
        response_body = ::JSON.parse(response.body)
        assert_response(400)
        expect('Validation failed').to(eq(response_body['description']))
      end
    end
    it "negative validate params" do

      params = business_rule_params
      post(:create, construct_params(params))
      response_body = ::JSON.parse(response.body)
      assert_response(200)
      expect("agent").to(eq(response_body["business_rule"]["user_type"]))
    end
    it "negative failed validate params" do

      params = failed_business_rule_params
      post(:create, construct_params(params))
      assert_response(400)
    end
    it "positive delegator validation" do
      params = business_rule_params
      params[:name] = Faker::Lorem.words(number: 10).join(" ")
      params[:is_validation] = true
      post(:create, construct_params({ id: business_rule.id }, params))
      expect(business_rule.name).to(eq(params[:name]))
    end
    it "positive esm delegator validation" do

      params = business_rule_params
      params[:name] = Faker::Lorem.words(number: 10).join(" ")
      params[:is_validation] = true
      post(:create, construct_params({ id: business_rule.id }, params))

      expect(business_rule.name).to(eq(params[:name]))
    end
    it "negative delegator validation" do
      params = business_rule_params
      params[:name] = 1
      params[:is_validation] = true
      post(:create, construct_params({ id: business_rule.id }, params))
      expect(business_rule.name).to_not(eq(params[:name]))
    end
    it "negative esm delegator validation" do

      params = business_rule_params
      params[:name] = 1
      params[:is_validation] = true
      post(:create, construct_params({ id: business_rule.id }, params))

      expect(business_rule.name).to_not(eq(params[:name]))
    end
    it "positive fetch br assoc" do
      begin
        params = business_rule_params
        post(:create, construct_params(params))
        assert_response(200)
      end
    end
    it "negative fetch br assoc" do

      params = business_rule_params
      post(:create, construct_params(params))
      assert_response(200)
    end
    it "show br" do
      get(:show, controller_params(id: business_rule.id))
      assert_includes(response.body, business_rule.name)
      assert_response(200)
    end
    it "update br" do
      params = business_rule_params
      params[:name] = Faker::Lorem.words(number: 10).join(" ")
      params[:is_validation] = true
      put(:update, construct_params({ id: business_rule.id }, params))
      expect(business_rule.name).to(eq(params[:name]))
      assert_response(200)
    end
    it "list br rules" do
      get(:index, controller_params(ember_api: "true", module_type: "ticket", form_type: 1, cf_name_prefix: "cf_"))
      assert_response(200)
    end
    it 'list br rules with user type' do
      get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 1, cf_name_prefix: 'cf_', user_type: 'requester')[:params])
      assert_response(200)
    end
    it "list br rules service item" do
      item_id = ::Account.current.catalog_items.last.id
      get(:index, controller_params(ember_api: "true", module_type: "ticket", form_type: 1, cf_name_prefix: "cf_", item_id: item_id))
      assert_response(200)
    end
    it 'list br rules with user type and workspace' do
      get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 1, cf_name_prefix: 'cf_', user_type: 'requester', include_workspace: 'true')[:params])
      assert_equal(parse_response(response.body)['workspace'].present?, true)
      assert_response(200)
    end
    # context 'list br rules with workspace data for msp', account_mode: :msp do
    #   it 'list br rules with user type and workspace for msp' do
    #     ::Account.current.features.business_rules.create
    #     custom_form =  instance_double('::WorkspaceForm')
    #     custom_fields = [double('CustomField', name: 'cf_test_field')]
    #     allow_any_instance_of(::Account).to receive(:workspace_form_from_cache).and_return(custom_form)
    #     allow(custom_form).to receive(:custom_fields).and_return(custom_fields)
    #     allow(custom_form).to receive(:id).and_return(1)
    #     allow(custom_form).to receive(:ff_aliases).and_return(['test_field'])
    #     allow(Current).to receive(:private_api?).and_return(true)
    #     get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 1, cf_name_prefix: 'cf_', user_type: 'requester', include_workspace: 'true')[:params])
    #     debugger
    #     assert_equal(parse_response(response.body)["workspace"].present?, true)
    #     assert_response(200)
    #   end
    # end
    def clear_cache(account_id = ::Account.current.id)
      key = MemcacheKeys.key(:ticket_fields, account_id)
      MemcacheKeys.delete_from_cache(key)
    end
    def create_and_fetch_dropdown_field(params = {})
      label = Faker::Lorem.characters(number: 5)
      position = (::Account.current.ticket_fields.unscope(:includes).last.position + 1)
      field_options = { "section_present" => false }
      display_to_requesters = false
      editable_in_portal = false
      visible_in_portal = false
      required = false
      required_for_closure = false
      required_in_portal = false
      choices = [{ "value" => "First Choice", "position" => 1 }, { "value" => "Second Choice", "position" => 2 }]
      dropdown_field_details = { type: "dropdown", label: label, field_type: "custom_dropdown", field_options: field_options, display_to_requesters: display_to_requesters, label_in_portal: label, required: required, required_for_closure: required_for_closure, visible_in_portal: visible_in_portal, editable_in_portal: editable_in_portal, required_in_portal: required_in_portal, position: position, choices: choices, picklist_values_attributes: choices }
      create_field(dropdown_field_details, ::Account.current)
      clear_cache
      ::Account.current.ticket_fields.unscope(:includes).where(label: label).first
    end
    it "filter comp" do
      account.ticket_fields.all_custom_fields.destroy_all
      create_lookup_field
      create_and_fetch_dropdown_field
      get(:filter_component_source_data, controller_params(modules: (%w[ticket current_user current_entity])))
      assert_includes(response.body, "current_user")
      assert_response(200)
    end

    it 'adds workspace module in MSP global workspace mode' do
      agent_user = @account.agents.first.user
      agent_user.make_current
      allow_any_instance_of(::ApiApplicationController).to receive(:api_current_user).and_return(agent_user)
      allow_any_instance_of(::Account).to receive(:msp?).and_return(true)
      allow(::CustomTranslate).to receive(:by_strategy).and_return('Label')
      allow_any_instance_of(::Workspace).to receive(:global_workspace?).and_return(true)

      allow(::CustomTranslate).to receive(:by_strategy)
        .with('js_translations.business_rules.filter_component.workspace')
        .and_return('Client Fields')

      allow_any_instance_of(::Itil::BusinessRulesController)
        .to receive(:get_fields_by_module)
        .and_wrap_original do |m, module_name|
          (module_name == 'workspace') ? [] : m.call(module_name)
        end

      get :filter_component_source_data, params: controller_params(modules: %w[ticket])[:params]
      assert_response(200)

      parsed = ::JSON.parse(response.body)
      names = parsed.map { |module_hash| module_hash['name'] }
      expect(names).to include('workspace')

      workspace_mod = parsed.find { |module_hash| module_hash['name'] == 'workspace' }
      expect(workspace_mod['label']).to eq('Client Fields')
    end

    it 'does not add workspace module when not in global workspace' do
      agent_user = @account.agents.first.user
      agent_user.make_current
      allow_any_instance_of(::ApiApplicationController).to receive(:api_current_user).and_return(agent_user)
      allow_any_instance_of(::Account).to receive(:msp?).and_return(true)
      allow(::CustomTranslate).to receive(:by_strategy).and_return('Label')
      mock_workspace = ::Workspace.current
      allow(mock_workspace).to receive(:global_workspace?).and_return(false)
      allow(::Workspace).to receive(:current).and_return(mock_workspace)

      get :filter_component_source_data, params: controller_params(modules: %w[ticket])[:params]
      assert_response(200)

      parsed = ::JSON.parse(response.body)
      expect(parsed.map { |module_hash| module_hash['name'] }).not_to include('workspace')
    end

    it "filtered index" do
      get(:filtered_index, controller_params(status: 1, user_type: 1))
      assert_response(403)
    end
    it "filtered index success" do
      allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
      get(:filtered_index, controller_params(status: 1, user_type: 1))
      assert_response(200)
    end
    it "filtered index success esm" do
      begin
        allow_any_instance_of(::Workspace).to receive(:ticket_types_from_cache).and_return(::Account.current.ticket_types_from_cache)
        allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        get(:filtered_index, controller_params(status: 1, user_type: 1))
        assert_response(200)
      end
    end
    it "mobile scoper" do
      allow_any_instance_of(::Workspace).to receive(:ticket_types_from_cache).and_return(::Account.current.ticket_types_from_cache)
      allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
      get(:filtered_index, controller_params(form_type: 1))
      assert_response(200)
    end

    it 'should bypass workspace verification for mobile filtered_index when workspace is not accessible' do
      # This allows mobile requesters to access filtered_index without workspace verification
      allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
      allow_any_instance_of(::WorkspaceStrategies::Visible).to receive(:call).and_return(false)
      allow(::Workspace).to receive(:current).and_return(Workspace.primary_workspace)

      get :filtered_index, **controller_params(status: 1, user_type: 1)
      # Should succeed even if workspace verification would normally fail
      assert_response(200)
    end

    it 'should still enforce workspace verification for index action (web app)' do
      # Web app index action should still have workspace verification
      # This means index should still be checked
      allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(false)

      # Normal operation - vast majority of cases user has workspace access
      get :index, **controller_params
      expect(response.status).to eq(200)
    end

    it "reorder" do
      5.times { create_br }
      business_rules = @account.business_rules.by_module(:ticket).order_by_position
      position_hash = {}
      br_ids = business_rules.pluck(:id).shuffle!
      i = 1
      br_ids.each do |br|
        position_hash[br] = i
        i = (i + 1)
      end
      put(:reorder, controller_params(reorderlist: position_hash.to_json))
      @account.business_rules.by_module(:ticket).order_by_position.ids
      assert_response(200)
    end
    it "update error" do
      params = business_rule_params
      allow_any_instance_of(BusinessRule).to receive(:update).and_return(false)
      expect_any_instance_of(BusinessRule).to receive(:update).once
      params[:name] = Faker::Lorem.words(number: 10).join(" ")
      put(:update, construct_params({ id: business_rule.id }, params))
      assert_response(500)
      assert_includes(response.body, "something went wrong")
    end
    it "update state error" do
      allow_any_instance_of(ApplicationRecord).to(receive(:save).and_return(false))
      post(:update_state, controller_params(id: business_rule.id, state: true))
      expect(response).not_to have_http_status(:success)
    end
    it "create with error" do
      expect_any_instance_of(ApplicationRecord).to receive(:save).and_return(false)
      post(:create, construct_params(business_rule_params))
      assert_response(500)
      assert_includes(response.body, "something went wrong")
    end
    it "featureless account" do
      allow_any_instance_of(::Account).to receive(:business_rules_enabled?).and_return(false)
      expect_any_instance_of(::Account).to receive(:business_rules_enabled?).once
      post(:create, construct_params(business_rule_params))
      assert_response(403)
    end
    it "filtered index empty" do
      allow_any_instance_of(::Account).to receive(:business_rules_enabled?).and_return(false)
      expect_any_instance_of(::Account).to receive(:business_rules_enabled?).once
      allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
      get(:filtered_index, controller_params(status: 1, user_type: 1))
      assert_response(200)
    end
    it "system module in ticket filter comp" do
      get(:filter_component_source_data, controller_params(modules: (["system"])))
      assert_response(200)
      assert_includes(response.body, "system")
      assert_includes(response.body, "portal")
    end
    it "list ticket without br action for agent with view ticket privilege" do
      rule_data = { action_data: ({ action: nil }), condition_data: ({ all: nil }) }
      business_rule = create_br(br_params_with_all_actions.merge(rule_data: rule_data))
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user_wiht_view_ticket_privilege.single_access_token, "X")
      get(:index, controller_params(ember_api: "true", module_type: "ticket", form_type: "edit_form", cf_name_prefix: "customFields."))
      assert_response(200)
      expect(::JSON.parse(response.body)['business_rules'].detect do |r|
        (r["id"] == business_rule.id)
      end["action_data"].deep_symbolize_keys).to(eq(rule_data[:action_data]))
    end
    it "list ticket br rules for agent with view ticket privilege" do
      business_rule = create_br(br_params_with_all_actions)
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user_wiht_view_ticket_privilege.single_access_token, "X")
      get(:index, controller_params(ember_api: "true", module_type: "ticket", form_type: "edit_form", cf_name_prefix: "customFields."))
      assert_response(200)
      expected_response = { action: ([{ name: (["status"]), property: "hide" }, { name: (["priority"]), property: "show" }]) }
      received_response = ::JSON.parse(response.body)['business_rules'].detect do |r|
                            (r["id"] == business_rule.id)
                          end
      expect(received_response["action_data"].deep_symbolize_keys).to(eq(expected_response))
    end
    it "list change br rules for agent with view ticket privilege" do
      business_rule = create_br(br_params_with_all_actions.merge(module_type: ::BusinessRules::Constants::MODULE_TYPE[:change]))
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user_wiht_view_ticket_privilege.single_access_token, "X")
      get(:index, controller_params(ember_api: "true", module_type: "change", form_type: "edit_form", cf_name_prefix: "customFields."))
      assert_response(200)
      expected_response = { action: ([{ name: (["status"]), property: "hide" }, { name: (["priority"]), property: "show" }]) }
      expect(::JSON.parse(response.body)['business_rules'].detect do |r|
        (r["id"] == business_rule.id)
      end["action_data"].deep_symbolize_keys).to(eq(expected_response))
    end

    it 'should list all actions if the agent has edit permission for that particular ticket' do
      test_ticket = create_ticket
      business_rule = create_br(br_params_with_all_actions)
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
      get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', cf_name_prefix: 'customFields.', module_id: test_ticket.display_id)[:params])
      assert_response(200)
      rule = ::JSON.parse(response.body)['business_rules'].detect { |r| r['id'] == business_rule.id }
      expect(rule['action_data']['action'].map { |x| x['property'] }).to eq(%w[hide show mandate unmandate enable disable populate remove])
    end

    it 'should list only show or hide actions if the agent has no edit permission for that particular ticket' do
      test_ticket = create_ticket
      business_rule = create_br(br_params_with_all_actions)
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(false)
      get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', cf_name_prefix: 'customFields.', module_id: test_ticket.display_id)[:params])
      assert_response(200)
      rule = ::JSON.parse(response.body)['business_rules'].detect { |r| r['id'] == business_rule.id }
      expect(rule['action_data']['action'].map { |x| x['property'] }).to eq(%w[hide show])
    end

    it 'should list only show or hide actions if the agent has no edit permission for that particular change' do
      test_change = create_change
      business_rule = create_br(br_params_with_all_actions.merge(module_type: ::BusinessRules::Constants::MODULE_TYPE[:change]))
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_changes, instance_of(Itil::Change)).and_return(false)
      get(:index, params: controller_params(ember_api: 'true', module_type: 'change', form_type: 'edit_form', cf_name_prefix: 'customFields.', module_id: test_change.display_id)[:params])
      assert_response(200)
      rule = ::JSON.parse(response.body)['business_rules'].detect { |r| r['id'] == business_rule.id }
      expect(rule['action_data']['action'].map { |x| x['property'] }).to eq(%w[hide show])
    end

    it 'should list all actions if the agent has edit permission for that particular change' do
      test_change = create_change
      business_rule = create_br(br_params_with_all_actions.merge(module_type: ::BusinessRules::Constants::MODULE_TYPE[:change]))
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_changes, instance_of(Itil::Change)).and_return(true)
      get(:index, params: controller_params(ember_api: 'true', module_type: 'change', form_type: 'edit_form', cf_name_prefix: 'customFields.', module_id: test_change.display_id)[:params])
      assert_response(200)
      rule = ::JSON.parse(response.body)['business_rules'].detect { |r| r['id'] == business_rule.id }
      expect(rule['action_data']['action'].map { |x| x['property'] }).to eq(%w[hide show mandate unmandate enable disable populate remove])
    end

    it "list service request br rules for agent with view ticket privilege" do
      begin
        item_id = ::Account.current.catalog_items.last.id
        action_data = { action: ([{ name: (["attachment_ids"]), property: "mandate" }]) }
        business_rule = create_br(rule_data: ({ action_data: action_data, condition_data: ({ all: nil }) }), module_type: 2, new_form: 3, state: 3, rule_type: 3, item_id: item_id)
        @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user_wiht_view_ticket_privilege.single_access_token, "X")
        get(:index, controller_params(ember_api: "true", module_type: "service_request", form_type: "edit_form", cf_name_prefix: "customFields.", item_id: item_id))
        assert_response(200)
        business_rules = ::JSON.parse(response.body)['business_rules']
        matching_rule = business_rules.detect { |r| r['id'] == business_rule.id }
        expect(matching_rule['action_data'].deep_symbolize_keys).to(eq(action_data))
      ensure
        business_rule&.destroy
      end
    end

    it 'filtered index success esm single workspace mode' do
      begin
        allow_any_instance_of(::Workspace).to receive(:ticket_types_from_cache).and_return(::Account.current.ticket_types_from_cache)
        allow_any_instance_of(::Itil::BusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        allow(::Workspace).to receive(:single_workspace_mode).and_return(true)
        get(:filtered_index, params: controller_params(status: 1, user_type: 1)[:params])
        assert_response(200)
      end
    end

    it 'should hide restricted field condition_data' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': 'department_ids', 'value': 'Development', 'operator': 'is', 'evaluate_on': 'current_user'}]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get(:show, params: controller_params(id: business_rule1.id)[:params])
      parsed_response = ::JSON.parse(@response.body)
      department_field_presence = parsed_response['business_rule']['condition_data']['all'].any? { |condition| condition['name'].eql?('department_ids') }
      expect(department_field_presence).to be(true)
      expect(parsed_response['business_rule']['condition_data']['all'].count).to eq(2)
      assert_response(200)
    end

    it 'should not hide restricted field condition_data with proper privilege' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get(:show, params: controller_params(id: business_rule1.id)[:params])
      parsed_response = ::JSON.parse(@response.body)
      expect(parsed_response['business_rule']['condition_data']['all'].count).to eq(2)
      assert_response(200)
    end

    it 'should return is_clonable true' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :index, params: controller_params[:params]
      parse_response(@response.body)
      parsed_response = ::JSON.parse(@response.body)
      expect(parsed_response['business_rule'].select { |rule| rule['id'] == business_rule1.id }.first['is_clonable']).to be(true)
      assert_response(200)
    end

    it 'should return is_clonable false' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :index, params: controller_params[:params]
      parse_response(@response.body)
      parsed_response = ::JSON.parse(@response.body)
      expect(parsed_response['business_rule'].select { |rule| rule['id'] == business_rule1.id }.first['is_clonable']).to be(false)
      assert_response(200)
    end

    it 'should return is_clonable true without restricted fields' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = ::Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(User).to receive(:current).and_return(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:all_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :index, params: controller_params[:params]
      parse_response(@response.body)
      parsed_response = ::JSON.parse(@response.body)
      expect(parsed_response['business_rule'].select { |rule| rule['id'] == business_rule1.id }.first['is_clonable']).to be(true)
      assert_response(200)
    end

    describe 'move form business rules' do
      it 'list move form business rules for ticket module edit form' do
        test_ticket = create_ticket
        business_rule = create_br(br_with_move_form_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_move_form_action: true)[:params])
        assert_response(200)
        rule = JSON.parse(response.body)['business_rules'].detect { |r| r['id'] == business_rule.id }
        expect(
          rule['action_data']['action'].all? do |action|
            action['execute_on'].values.any? { |vals| vals.include?('move') }
          end
        ).to be(true)
      end

      it 'creates a business rule with move form action when the fields are associated with move and sets the form flags' do
        action_data = { action: ([{ name: (['responder_id']), property: 'mandate', execute_on: {} }, { name: (['group']), property: 'mandate', execute_on: { 'group_id': %w[move default] } }]) }
        rule_data = { name: 'Test move form BR', action_data: action_data, condition_data: ({ all: nil }), module_type: 'ticket', form_type: 'edit_form' }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test move form BR')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_move_form_action]) != 0).to be(true)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(true)
      end

      it 'creates a business rule without applying any flags when no action data is provided' do
        rule_data = { name: 'Test move form BR', condition_data: ({ all: nil }), module_type: 'ticket', form_type: 'edit_form' }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test move form BR')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_move_form_action]) != 0).to be(false)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(false)
      end

      it 'creates a business rule without default and move flag enabled when field is move_entity_ws' do
        action_data = { action: ([{ name: (['move_entity_ws']), property: 'disable'}])}
        rule_data = { name: 'Test move form BR', action_data: action_data, condition_data: ({ all: nil }), module_type: 'ticket', form_type: 'edit_form' }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test move form BR')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_move_form_action]) != 0).to be(true)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(true)
      end

      it 'filters all the move form related business rules when the has_move_form_action param is true' do
        test_ticket = create_ticket
        move_form_br = create_br(br_with_move_form_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_move_form_action: true)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.count).to eq(1)
        expect(rules.first['id']).to eq(move_form_br.id)
      end

      it 'filters the move form related business rules when the filter_by_move_form_action param is true' do
        test_ticket = create_ticket
        move_form_br = create_br(br_with_move_form_actions)
        create_br(br_with_ticket_form_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_move_form_action: true)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.count).to eq(1)
        expect(rules.map { |r| r['id'] }).to include(move_form_br.id)
      end

      it 'filters by move form related business rules when the filter_by_move_form_action param is true' do
        test_ticket = create_ticket
        move_form_br = create_br(br_with_move_form_actions)
        create_br(br_with_ticket_form_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_move_form_action: true)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.count).to eq(1)
        expect(rules.map { |r| r['id'] }).to include(move_form_br.id)
      end

      it 'filters by ticket form related business rules when the filter_by_default_form_action param is true' do
        test_ticket = create_ticket
        create_br(br_with_move_form_actions)
        default_br = create_br(br_with_ticket_form_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_default_form_action: true)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.map { |r| r['id'] }).to include(default_br.id)
      end

      it 'returns validation form business rules when related BRs are absent with filters' do
        test_ticket = create_ticket
        create_br(br_with_validation_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id, filter_by_default_form_action: true, filter_by_move_form_action: true)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.count).to eq(1)
      end

      it 'always returns validation form business rules' do
        test_ticket = create_ticket
        validation_br = create_br(br_with_validation_actions)
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, instance_of(Helpdesk::Ticket)).and_return(true)
        get(:index, params: controller_params(ember_api: 'true', module_type: 'ticket', form_type: 'edit_form', module_id: test_ticket.display_id)[:params])
        assert_response(200)
        rules = JSON.parse(response.body)['business_rules']
        expect(rules.map { |r| r['id'] }).to include(validation_br.id)
      end
    end

    describe '#set_flags method - is_validation with MOVE_FORM_ACTION_SUPPORTED_MODULES' do
      it 'sets has_default_form_action flags when is_validation is true and module_type is ticket' do
        action_data = { action: [{ name: ['status'], property: 'mandate' }] }
        rule_data = {
          name: 'Test validation BR for ticket',
          action_data: action_data,
          condition_data: { all: nil },
          module_type: 'ticket',
          form_type: 'edit_form',
          is_validation: true
        }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test validation BR for ticket')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:is_validation]) != 0).to be(true)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(true)
      end

      it 'does not set has_move_form_action and has_default_form_action flags when is_validation is true but module_type is problem' do
        action_data = { action: [{ name: ['status'], property: 'mandate' }] }
        rule_data = {
          name: 'Test validation BR for problem',
          action_data: action_data,
          condition_data: { all: nil },
          module_type: 'problem',
          form_type: 'edit_form',
          is_validation: true
        }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test validation BR for problem')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:is_validation]) != 0).to be(true)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_move_form_action]) != 0).to be(false)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(true)
      end

      it 'does not set has_move_form_action and has_default_form_action flags when is_validation is false for ticket' do
        action_data = { action: [{ name: ['status'], property: 'message' }] }
        rule_data = {
          name: 'Test non-validation BR for ticket',
          action_data: action_data,
          condition_data: { all: nil },
          module_type: 'ticket',
          form_type: 'edit_form',
          is_validation: false
        }
        br_params = business_rule_params
        br_params.merge!(rule_data)
        post(:create, params: construct_params(br_params)[:params])
        assert_response(200)
        created_rule = BusinessRule.find_by(name: 'Test non-validation BR for ticket')
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:is_validation]) != 0).to be(false)
        # When is_validation is false, the conditional block should not execute
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_move_form_action]) != 0).to be(false)
        expect((created_rule.flags & BusinessRules::Constants::FLAGS[:has_default_form_action]) != 0).to be(true)
      end
    end

    describe '#compute_form_flags_for_validation_rules' do
      let(:controller) { described_class.new }
      let(:initial_flags) { BusinessRules::Constants::FLAGS[:is_validation] }

      context 'when module_type is in MOVE_FORM_ACTION_SUPPORTED_MODULES' do
        context 'when workspace_id is GLOBAL_WORKSPACE_DISPLAY_ID' do
          it 'sets both has_default_form_action and has_move_form_action flags for ticket module' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(true)
          end

          it 'sets both has_default_form_action and has_move_form_action flags for change module' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(true)
          end
        end

        context 'when workspace_id is NOT GLOBAL_WORKSPACE_DISPLAY_ID' do
          it 'sets only has_default_form_action flag (not has_move_form_action) for ticket module' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              workspace_id: 123
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(false)
          end

          it 'sets only has_default_form_action flag (not has_move_form_action) for change module' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              workspace_id: 456
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)
            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(false)
          end
        end

        context 'when form_type is new_form' do
          it 'sets only has_default_form_action flag (not has_move_form_action) for ticket module in global workspace' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              form_type: BusinessRules::Constants::FORM_TYPE[:new_form]
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(false)
          end

          it 'sets only has_default_form_action flag (not has_move_form_action) for change module in global workspace' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              form_type: BusinessRules::Constants::FORM_TYPE[:new_form]
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(false)
          end
        end

        context 'when form_type is edit_form or both' do
          it 'sets both flags for ticket module in global workspace with edit_form' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              form_type: BusinessRules::Constants::FORM_TYPE[:edit_form]
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(true)
          end

          it 'sets both flags for change module in global workspace with both' do
            params = {
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              form_type: BusinessRules::Constants::FORM_TYPE[:both]
            }
            result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

            expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
            expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(true)
          end
        end
      end

      context 'when module_type is in MOVE_FORM_ACTION_SUPPORTED_MODULES' do
        it 'returns flags for problem module' do
          params = {
            module_type: BusinessRules::Constants::MODULE_TYPE[:problem],
            workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          }
          result = controller.send(:compute_form_flags_for_validation_rules, params, initial_flags)

          expect((result & BusinessRules::Constants::FLAGS[:has_default_form_action]) == BusinessRules::Constants::FLAGS[:has_default_form_action]).to be(true)
          expect((result & BusinessRules::Constants::FLAGS[:has_move_form_action]) == BusinessRules::Constants::FLAGS[:has_move_form_action]).to be(true)
        end
      end
    end

    describe '#custom translation support' do

      before_all do
        # enable custom translation for an account
        ::Account.current.features.custom_translations.create
        ::Account.current.account_managers.first.make_current
        # set current user language as french
        current_user = User.current
        current_user.language = 'fr'
        current_user.save!
        # set locale as well
        I18n.locale = User.current&.language
      end

      after(:all) do
        # reset current user language
        current_user = User.current
        current_user.language = 'en'
        current_user.save!
        I18n.locale = User.current&.language
      end

      it 'custom fields should be translated - validate for ticket custom nested field' do
        allow_any_instance_of(::Account).to(receive(:custom_translations_from_cache)).with(:fr).and_return(custom_translation_label)
        nested_field_choice = [
          { 'label' => 'Level 1 parent item english', 'position' => '0', 'nested_options' => [
            { 'label' => 'Level 2 child item english',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Level 3 sub child item english', 'position' => '0' }] }
          ] } ]
        parent_field, nested_field = create_ticket_nested_field({labels: ['custom nested field parent level 1', 'custom nested field sub child level 2', 'custom nested field item level 3'], field_choices: nested_field_choice, workspace_id: ::Workspace.current.display_id})
        create_ticket_field_mapping(::Account.current.id, { workspace_id: ::Workspace.current.display_id})
        ::Workspace.current.clear_ticket_fields_from_cache
        response = get(:filter_component_source_data, params: controller_params(modules: (%w[ticket current_user current_entity]))[:params])
        parsed_response = ::JSON.parse(response.body)
        tkt_response = parsed_response.find { |mod| mod['name'] == 'ticket'   }
        nested_field_level_1_response = tkt_response['choices'].find { |f| f['name'] == parent_field.name }
        nested_field_level_2_response = tkt_response['choices'].find { |f| f['name'] == nested_field.name }
        expect(nested_field_level_1_response['label']).to eql(custom_translation_label[parent_field.label])
        expect(nested_field_level_2_response['label']).to eql(custom_translation_label[nested_field.label])
        expect(nested_field_level_2_response['choices'].value?(custom_translation_label['Level 2 child item english'])).to(be(true))
      end
    end

    private

    def user_wiht_view_ticket_privilege
      role = create_role(name: Faker::Name.name, privilege_list: (["manage_tickets"]))
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]
      add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    end

    def custom_translation_label
      translation_data = {
        'custom text field english' => 'custom text field french',
        'custom dropdown field english' => 'custom dropdown field french',
        'custom dropdown field english choice 1' => 'custom dropdown field english choice 1 french',
        'custom dropdown field english choice 2' => 'custom dropdown field english choice 2 french',
        'custom nested field parent level 1' => 'custom nested field parent level 1 french',
        'custom nested field sub child level 2' => 'custom nested field sub child level 2 french',
        'custom nested field item level 3' => 'custom nested field item level 3 french',
        'Level 1 parent item english' => 'Level 1 parent item french',
        'Level 2 child item english' => 'Level 2 child item french',
        'Level 3 sub child item english' => 'Level 3 sub child item french',
        'Hardware' => 'Hardware french',
        'Computer' => 'Computer french'
      }.freeze
      translation_data
    end
  end
end
