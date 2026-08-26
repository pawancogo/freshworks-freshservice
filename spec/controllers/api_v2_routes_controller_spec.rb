# frozen_string_literal: true
require 'spec_helper'
describe ApiV2RoutesController do
  include RolesHelper
  include AccountHelper
  include ContactFieldsHelper

  setup :activate_authlogic

  describe "#test_admin_support_onboarding_channels_route" do
    before(:each) do
      @account.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
    end

    it "should render support_onboarding_channels page" do
      get :route , params: {'routing_html' => true, 'module_name' => 'admin', 'controller_name' => 'support_channels', 'workspace_id' => Workspace.current.id }
      expect(response).to be_successful
      response.should render_template 'admin/support_channels/_index'
    end
  end

  describe "#test_admin_phone_route" do
    before(:each) do
      @account.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
    end

    it "if non admin should be redirected" do
      log_in(create_dummy_customer)
      get :route , params: {"routing_html" => true, "module_name" => "admin", "controller_name" => "phone"}
      response.should redirect_to support_login_path
    end

    it "if freshcaller not integrated go to create and link page" do
      get :route , params: {"routing_html" => true, "module_name" => "admin", "controller_name" => "phone"}
      response.should be_successful
      response.should render_template 'admin/phone/_index'
    end

    it "if freshcaller is integrated go to the page with domain" do
      create_fs_app
      get :route , params: {"routing_html" => true, "module_name" => "admin", "controller_name" => "phone"}
      response.should be_successful
      response.should render_template 'admin/phone/_index'
    end

    private

    def create_fs_app
      fc_app = @account.installed_applications.build(application: freshcaller_account, configs: {domain_name: Faker::Internet.url, account_id: @account.id, email: Faker::Internet.email})
      fc_app.save
    end

    def freshcaller_account
      Integrations::Application.find_by(name: Integrations::Constants::HIDDEN_APPS[:freshcaller])
    end

    def fc_application
      Account.current.freshcaller_account
    end
  end

  describe "#test_admin_cmdb_application_fields_route" do

    before(:each) do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
    end

    it "if non admin should be redirected" do
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'IT Agent').id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      restricted_agent = add_test_esm_agent(@account, ws_info)
      restricted_agent.privileges = 1
      restricted_agent.save
      log_in(restricted_agent)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'application_fields' }
      response.should redirect_to support_login_path
    end

    it "should render cmdb_application_fields page" do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'application_fields' }
      expect(response).to be_successful
      response.should render_template 'admin/application_fields/_index'
    end
  end

  describe '#test_admin_vendor_fields_route' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @account.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
    end

    it 'if non admin should be redirected' do
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'IT Agent').id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      restricted_agent = add_test_esm_agent(@account, ws_info)
      restricted_agent.privileges = 1
      restricted_agent.save
      log_in(restricted_agent)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'vendor_fields' }
      response.should redirect_to support_login_path
    end

    it 'should render vendor_fields page' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'vendor_fields' }
      expect(response).to be_successful
      response.should render_template 'admin/vendor_fields/_index'
    end
  end

  describe '#test_admin_business_rules_route' do

    before(:each) do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @account.make_current
      @account.features.business_rules.create unless @account.features_included?(:business_rules)
    end

    it 'if non admin should be redirected' do
      log_in(create_dummy_customer)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'business_rules' }
      response.should redirect_to support_login_path
    end

    it 'should render business_rules page' do
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'business_rules' }
      expect(response).to be_successful
      response.should render_template 'admin/business_rules/_index'
    end

    it 'should render business_rules clone' do
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user' }]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'business_rules', id: business_rule1.id, action_name: 'clone' }
      expect(response).to be_successful
      response.should render_template 'admin/business_rules/_clone'
    ensure
      business_rule1.destroy
    end

    it 'should not render business_rules clone' do
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user' }]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'business_rules', id: business_rule1.id, action_name: 'clone' }
      expect(response).to have_http_status(302)
      response.should_not render_template 'admin/business_rules/_clone'
    ensure
      business_rule1.destroy
    end

    it 'should not render service_request_business_rules page for global workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(template_type: 0))
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'service_request_business_rules', id: 33, action_name: 'edit' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end

    it 'should render service_request_business_rules page for primary workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :route, params: { routing_html: false, module_name: 'admin', controller_name: 'service_request_business_rules', id: business_rule1.id, action_name: 'edit'}
      expect(response).to be_successful
    end

    it 'should not render service_request_business_rules page for global workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'service_request_business_rules', id: 33 , workspace_id: 1 , action_name: 'edit'}
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end

    it 'should not render ticket_task_business_rules page for local workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      primary_workspace = Workspace.primary_workspace
      allow(Workspace).to receive(:current).and_return(primary_workspace)
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/admin/ticket_task_business_rules')
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'ticket_task_business_rules', id: 33, workspace_id: primary_workspace.try(:display_id), action_name: 'edit' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end

    it 'should render ticket_task_business_rules page for global workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      global_workspace = Workspace.global_workspace
      allow(Workspace).to receive(:current).and_return(global_workspace)
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/admin/ticket_task_business_rules')
      rule1_data = {'action_data': {'action': [{'name': %W(owner_id), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'group_id', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket_task' }]}}
      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      get :route, params: { routing_html: false, module_name: 'admin', controller_name: 'ticket_task_business_rules', id: business_rule1.id, action_name: 'edit', workspace_id: global_workspace.try(:display_id) }
      expect(response).to be_successful
    end

    it 'should not render ticket_task_business_rules page for local workspace' do
      @account.make_current
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      primary_workspace = Workspace.primary_workspace
      allow(Workspace).to receive(:current).and_return(primary_workspace)
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/admin/ticket_task_business_rules')
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'ticket_task_business_rules', id: 33, workspace_id: primary_workspace.try(:display_id), action_name: 'edit' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end
  end

  describe '#test_workflow_log_and_orch_center_route' do
    before(:each) do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @account.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.enable_workflow_apps! unless @account.workflow_apps?
      @account.features.workflow_orchestration.create unless @account.workflow_orchestration?
    end

    it 'should render workflow logs page' do
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'workflow_execution_logs', workspace_id: Workspace.current.id }
      expect(response).to be_successful
      response.should render_template 'admin/workflow_execution_logs/_index'
    end

    it 'should render workflow logs page when referred from workflow (execution logs link)' do
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'workflow_execution_logs', ref_wf_title: 'test_wf', ref_wf_type: 'ticket', workspace_id: Workspace.current.id }
      expect(response).to be_successful
      response.should render_template 'admin/workflow_execution_logs/_index'
    end

    it 'should render workflow logs page when manage alert workflow is true (execution logs link)' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'workflow_execution_logs', ref_wf_title: 'test_wf', ref_wf_type: 'ticket', workspace_id: Workspace.current.id }
      expect(response).to be_successful
      response.should render_template 'admin/workflow_execution_logs/_index'
    end

    it 'should redirect with access denied when both manage_dispatch_rules and manage_alert_workflows privileges are false' do
      allow_any_instance_of(WorkspaceStrategies::Visible).to receive(:call).and_return(true)
      # Mock the request.fullpath to ensure it matches the condition
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/admin/workflow_execution_logs')
      # Mock privileges with any arguments to return false for our specific privileges
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules, any_args).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows, any_args).and_return(false)
      get :route, params: { routing_html: true, module_name: 'admin', controller_name: 'workflow_execution_logs', workspace_id: Workspace.current.id }
      expect(response.status).to eq(302)
    end

    it 'should render orchestration center page' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      @account.features.workflow_orchestration.create
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'orchestration_center', workspace_id: Workspace.current.id }
      expect(response).to be_successful
      response.should render_template 'admin/orchestration_center/_index'
    end
  end

  describe '#saas_app_management_route' do
    before(:each) do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @account.make_current
      unless SubscriptionPlan::SAAS_MANAGEMENT_PLANS.key?(@account.subscription.plan_id)
        plan = SubscriptionPlan.find_by(name: 'Enterprise')
        subscription = @account.subscription
        subscription.plan_id = plan.id
        subscription.save
      end
    end

    it 'should render saas management page' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      subscription = @account.subscription
      subscription.plan_id = 14
      subscription.sneaky_save_and_clear_cache
      Workspace.primary_workspace.make_current
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'saas_management' }
      expect(response).to be_successful
      response.should render_template 'admin/saas_management/_index'
    end

    it 'should not render saas management page for non-admin' do
      @new_role = create_ticket_restricted_role
      roles = [{role_id: @new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
      @agent_without_privilege = add_test_agent(@account, { user_roles_attributes: roles })
      log_in(@agent_without_privilege)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'saas_management' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end
  end

  describe '#esm csat and credentials route' do

    before(:each) do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @primary_workspace = Workspace.primary_workspace.make_current
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
    end

    it 'should not render survey page' do
      log_in(create_dummy_customer)
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(false)
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'surveys' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end

    it 'should render survey page' do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'surveys' }
      expect(response).to be_successful
      @account.workspaces.find_by(primary: true).make_current
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'surveys' }
      expect(response).to be_successful
    end

    context 'csat survey serv' do
      it 'should render survey page' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'surveys' }
        expect(response.body).to include("ws/#{Workspace.current.display_id}/a/admin/surveys")
      end

      it 'should not render survey page if access not present' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
        allow_any_instance_of(User).to receive(:privilege?).with(:view_surveys, nil, options: {} ).and_return(false)
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'surveys' }
        expect(response.status).to be(302)
      end
    end

    it 'should not render credentials page' do
      log_in(create_dummy_customer)
      allow_any_instance_of(ApiV2RoutesController).to receive(:workspace_module?).and_return(false)
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'credentials' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'credentials' }
      expect(response).not_to be_successful
      response.should redirect_to support_login_path
    end

    it 'should render credentials page' do
      @account.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      get :route , params: { routing_html: false, module_name: 'admin', controller_name: 'credentials' }
      expect(response).to be_successful
    end
  end

  describe 'client_fields route', account_mode: :msp do

    before(:each) do
      login_admin
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
    end

    it 'should render client fields page' do
      get :route, params: { routing_html: true, module_name: 'admin', controller_name: 'client_fields' }
      expect(response).to be_successful
    end

    it 'should not render client page if access not present' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, options: {} ).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_fields_and_tags, nil, options: {} ).and_return(false)
      get :route , params: { routing_html: true, module_name: 'admin', controller_name: 'client_fields' }
      expect(response.status).to be(302)
    end
  end

  describe '#invalid_ws_for_task_business_rule' do
    before(:each) do
      @account.make_current
      @primary_workspace = Workspace.primary_workspace
      @global_workspace = Workspace.global_workspace
    end

    context 'in single workspace mode' do
      before(:each) do
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        allow(Workspace.primary_workspace).to receive(:display_id).and_return(@primary_workspace.display_id)
      end

      it 'returns false when params workspace_id matches primary workspace display_id and Workspace.current matches' do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        controller.params[:workspace_id] = @primary_workspace.display_id.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, @primary_workspace.display_id)
        expect(result).to be false
      end

      it 'returns true when params workspace_id does not match primary workspace display_id' do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        controller.params[:workspace_id] = '999'
        result = controller.send(:invalid_ws_for_task_business_rule, 999)
        expect(result).to be true
      end

      it 'returns true when Workspace.current does not match primary workspace display_id' do
        other_workspace = FactoryBot.build_stubbed(:workspace, display_id: 999)
        allow(Workspace).to receive(:current).and_return(other_workspace)
        controller.params[:workspace_id] = @primary_workspace.display_id.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, @primary_workspace.display_id)
        expect(result).to be true
      end

      it 'returns true when both params workspace_id and Workspace.current do not match' do
        other_workspace = FactoryBot.build_stubbed(:workspace, display_id: 999)
        allow(Workspace).to receive(:current).and_return(other_workspace)
        controller.params[:workspace_id] = '888'
        result = controller.send(:invalid_ws_for_task_business_rule, 888)
        expect(result).to be true
      end

      it 'returns true when Workspace.current is nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        controller.params[:workspace_id] = @primary_workspace.display_id.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, @primary_workspace.display_id)
        expect(result).to be true
      end
    end

    context 'in multi workspace mode' do
      before(:each) do
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      end

      it 'returns false when params workspace_id matches global workspace display_id and Workspace.current matches' do
        allow(Workspace).to receive(:current).and_return(@global_workspace)
        controller.params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(result).to be false
      end

      it 'returns true when params workspace_id does not match global workspace display_id' do
        allow(Workspace).to receive(:current).and_return(@global_workspace)
        controller.params[:workspace_id] = @primary_workspace.display_id.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, @primary_workspace.display_id)
        expect(result).to be true
      end

      it 'returns true when Workspace.current does not match global workspace display_id' do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        controller.params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(result).to be true
      end

      it 'returns true when both params workspace_id and Workspace.current do not match global workspace' do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        controller.params[:workspace_id] = '999'
        result = controller.send(:invalid_ws_for_task_business_rule, 999)
        expect(result).to be true
      end

      it 'returns true when Workspace.current is nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        controller.params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
        result = controller.send(:invalid_ws_for_task_business_rule, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(result).to be true
      end
    end

    context 'edge cases' do
      it 'handles string comparison correctly for workspace_id' do
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        primary_ws = FactoryBot.build_stubbed(:workspace, display_id: 123)
        allow(Workspace).to receive(:primary_workspace).and_return(primary_ws)
        allow(Workspace).to receive(:current).and_return(primary_ws)
        controller.params[:workspace_id] = '123'
        result = controller.send(:invalid_ws_for_task_business_rule, 123)
        expect(result).to be false
      end

      it 'handles nil params workspace_id' do
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        allow(Workspace.primary_workspace).to receive(:display_id).and_return(@primary_workspace.display_id)
        controller.params[:workspace_id] = nil
        result = controller.send(:invalid_ws_for_task_business_rule, @primary_workspace.display_id)
        expect(result).to be true
      end
    end
  end
end
