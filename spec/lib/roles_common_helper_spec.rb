# frozen_string_literal: true

require 'spec_helper'

describe RolesCommonHelper do
  include Admin::RolesHelper
  include ActionView::Helpers::TagHelper
  include ActionView::Helpers::FormHelper
  include ActionView::Context
  setup :activate_authlogic

  def msp_content_change(content, ele = {})
    @account.msp_enabled? ? I18n.t("#{content}_msp", **ele) : I18n.t(content, **ele)
  end

  def is_assets_enabled?
    defined?(@assets_enabled) ? @assets_enabled : @assets_enabled = Asset::CiTypeToAssetType.is_assets_enabled?
  end

  def ci_type_to_asset_type(source)
    is_assets_enabled? ? source.concat('_assets') : source
  end

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
  end

  it 'should update specific permission keys for esm enabled accounts' do

    @account.add_feature(:workflow)
    element = [{dom_type: "radio_button", id: "not_administrator", privilege: "0", class: "default"}, {dom_type: "radio_button", id: "operational_admin", privilege: "view_admin", class: "nested", children: [{dom_type: "check_box", id: "manage_users", class: "nested", children: [{dom_type: "check_box", id: "assume_agent_identity"}]}, {dom_type: "check_box", id: "manage_canned_responses"}, {dom_type: "check_box", id: "manage_dispatch_rules"}, {dom_type: "check_box", id: "manage_supervisor_rules"}, {dom_type: "check_box", id: "manage_scenario_automation_rules"}, {dom_type: "check_box", id: "manage_email_settings"}, {dom_type: "check_box", id: "manage_ticket_templates", feature: "form_templates"}, {dom_type: "check_box", id: "manage_change_templates", feature: "form_templates"}, {dom_type: "check_box", id: "manage_configuration_settings"}, {dom_type: "check_box", id: "configure_financial_management" }, {dom_type: "check_box", id: "view_contacts", class: "nested", children: [{dom_type: "check_box", id: "manage_contacts"}, {dom_type: "check_box", id: "assume_contact_identity"}, {dom_type: "check_box", id: "delete_contact"}]}, {dom_type: "check_box", id: "view_department", class: "nested", children: [{dom_type: "check_box", id: "manage_department"}, {dom_type: "check_box", id: "delete_department"}]}, {dom_type: "check_box", id: "edit_service_catalog", class: "nested", feature: "service_catalog", children: [{dom_type: "check_box", id: "delete_service_catalog"}]}, {dom_type: "check_box", id: "manage_change_lifecycle"}, {dom_type: "check_box", id: "manage_closure_rules"}, {dom_type: "check_box", id: "schedule_tickets"}, {dom_type: "check_box", id: "manage_agent_availability"}, {dom_type: "check_box", id: "manage_status_page_configs", feature: "status_page"}, {dom_type: "check_box", privilege: "manage_all_projects", id: "fr_manage_all_projects", feature: "fr_project"}, {dom_type: "check_box", id: "manage_fields_and_tags" }, {dom_type: "check_box", id: "manage_business_calendars_and_sla_policies" }, {dom_type: "check_box", id: "manage_customer_satisfaction_surveys" }, {dom_type: "check_box", id: "configure_gamification" }, {dom_type: "check_box", id: "manage_sandbox", feature: "sandbox_display" }, {dom_type: "check_box", id: "manage_credentials" }, {dom_type: "check_box", id: "manage_audit_logs", feature: "audit_log" }, {dom_type: "check_box", id: "configure_alert_management", feature: "alert_management" }, {dom_type: "check_box", id: "view_schedules", class: "nested", feature: "oncall_scheduling" , children: [{dom_type: "check_box", id: "manage_schedules"}]}]}, {dom_type: "radio_button", id: "admin_tasks", class: "nested", children: [{dom_type: "hidden_field", id: "view_admin"}, {dom_type: "hidden_field", id: "manage_users"}, {dom_type: "hidden_field", id: "assume_agent_identity"}, {dom_type: "hidden_field", id: "manage_canned_responses"}, {dom_type: "hidden_field", id: "manage_dispatch_rules"}, {dom_type: "hidden_field", id: "manage_supervisor_rules"}, {dom_type: "hidden_field", id: "manage_scenario_automation_rules"}, {dom_type: "hidden_field", id: "manage_email_settings"}, {dom_type: "hidden_field", id: "manage_ticket_templates"}, {dom_type: "hidden_field", id: "manage_change_templates"}, {dom_type: "hidden_field", id: "manage_configuration_settings"}, {dom_type: "hidden_field", id: "view_contacts"}, {dom_type: "hidden_field", id: "manage_contacts"}, {dom_type: "hidden_field", id: "assume_contact_identity"}, {dom_type: "hidden_field", id: "delete_contact"}, {dom_type: "hidden_field", id: "view_department"}, {dom_type: "hidden_field", id: "manage_department"}, {dom_type: "hidden_field", id: "delete_department"}, {dom_type: "hidden_field", id:"manage_cost"}, {dom_type: "hidden_field", id: "edit_service_catalog"}, {dom_type: "hidden_field", id: "delete_service_catalog"}, {dom_type: "hidden_field", id: "manage_change_lifecycle"}, {dom_type: "hidden_field", id: "manage_closure_rules"}, { dom_type: "hidden_field", id: "schedule_tickets"}, {dom_type: "hidden_field", id: "manage_agent_availability"}, {dom_type: "hidden_field", id: "manage_status_page_configs"}, {dom_type: "hidden_field", id: "manage_fields_and_tags" }, {dom_type: "hidden_field", id: "manage_business_calendars_and_sla_policies" }, {dom_type: "hidden_field", id: "manage_customer_satisfaction_surveys" }, {dom_type: "hidden_field", id: "configure_gamification" }, {dom_type: "hidden_field", id: "manage_sandbox", feature: "sandbox_display" }, {dom_type: "hidden_field", id: "manage_credentials" }, {dom_type: "hidden_field", id: "manage_audit_logs", feature: "audit_log" }, {dom_type: "hidden_field", id: "configure_alert_management", feature: "alert_management" }, {dom_type: "hidden_field", id: "view_schedules", feature: "oncall_scheduling" }, {dom_type: "hidden_field", id: "manage_schedules", feature: "oncall_scheduling" }, {dom_type: "hidden_field", id: "configure_financial_management" }, {dom_type: "check_box", id: "manage_account"}]}]
    parent = "admin"
    role = @account.roles.new
    instance_variable_set(:@role, role)
    response = process_children(element, parent, false)
    response.should =~ /manage_agents_and_groups_and_roles/
    response.should =~ /manage_email_settings_esm/
    response.should =~ /manage_workflow_rules_and_priority_matrix/
    response.should =~ /manage_canned_responses/
    response.should =~ /manage_business_calendars_and_sla_and_ola_policies/
  end

  it 'should update manage_users keys for esm enabled accounts in multi workspace mode' do

    @account.workspaces.create({ name: "HR #{rand(101..200)}", account_id: @account.id,
                                             state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
    @account.add_feature(:workflow)
    element = [{dom_type: "radio_button", id: "not_administrator", privilege: "0", class: "default"}, {dom_type: "radio_button", id: "operational_admin", privilege: "view_admin", class: "nested", children: [{dom_type: "check_box", id: "manage_users", class: "nested", children: [{dom_type: "check_box", id: "assume_agent_identity"}]}, {dom_type: "check_box", id: "manage_canned_responses"}, {dom_type: "check_box", id: "manage_dispatch_rules"}, {dom_type: "check_box", id: "manage_supervisor_rules"}, {dom_type: "check_box", id: "manage_scenario_automation_rules"}, {dom_type: "check_box", id: "manage_email_settings"}, {dom_type: "check_box", id: "manage_ticket_templates", feature: "form_templates"}, {dom_type: "check_box", id: "manage_change_templates", feature: "form_templates"}, {dom_type: "check_box", id: "manage_configuration_settings"}, {dom_type: "check_box", id: "configure_financial_management" }, {dom_type: "check_box", id: "view_contacts", class: "nested", children: [{dom_type: "check_box", id: "manage_contacts"}, {dom_type: "check_box", id: "assume_contact_identity"}, {dom_type: "check_box", id: "delete_contact"}]}, {dom_type: "check_box", id: "view_department", class: "nested", children: [{dom_type: "check_box", id: "manage_department"}, {dom_type: "check_box", id: "delete_department"}]}, {dom_type: "check_box", id: "edit_service_catalog", class: "nested", feature: "service_catalog", children: [{dom_type: "check_box", id: "delete_service_catalog"}]}, {dom_type: "check_box", id: "manage_change_lifecycle"}, {dom_type: "check_box", id: "manage_closure_rules"}, {dom_type: "check_box", id: "schedule_tickets"}, {dom_type: "check_box", id: "manage_agent_availability"}, {dom_type: "check_box", id: "manage_status_page_configs", feature: "status_page"}, {dom_type: "check_box", privilege: "manage_all_projects", id: "fr_manage_all_projects", feature: "fr_project"}, {dom_type: "check_box", id: "manage_fields_and_tags" }, {dom_type: "check_box", id: "manage_business_calendars_and_sla_policies" }, {dom_type: "check_box", id: "manage_customer_satisfaction_surveys" }, {dom_type: "check_box", id: "configure_gamification" }, {dom_type: "check_box", id: "manage_sandbox", feature: "sandbox_display" }, {dom_type: "check_box", id: "manage_credentials" }, {dom_type: "check_box", id: "manage_audit_logs", feature: "audit_log" }, {dom_type: "check_box", id: "configure_alert_management", feature: "alert_management" }, {dom_type: "check_box", id: "view_schedules", class: "nested", feature: "oncall_scheduling" , children: [{dom_type: "check_box", id: "manage_schedules"}]}]}, {dom_type: "radio_button", id: "admin_tasks", class: "nested", children: [{dom_type: "hidden_field", id: "view_admin"}, {dom_type: "hidden_field", id: "manage_users"}, {dom_type: "hidden_field", id: "assume_agent_identity"}, {dom_type: "hidden_field", id: "manage_canned_responses"}, {dom_type: "hidden_field", id: "manage_dispatch_rules"}, {dom_type: "hidden_field", id: "manage_supervisor_rules"}, {dom_type: "hidden_field", id: "manage_scenario_automation_rules"}, {dom_type: "hidden_field", id: "manage_email_settings"}, {dom_type: "hidden_field", id: "manage_ticket_templates"}, {dom_type: "hidden_field", id: "manage_change_templates"}, {dom_type: "hidden_field", id: "manage_configuration_settings"}, {dom_type: "hidden_field", id: "view_contacts"}, {dom_type: "hidden_field", id: "manage_contacts"}, {dom_type: "hidden_field", id: "assume_contact_identity"}, {dom_type: "hidden_field", id: "delete_contact"}, {dom_type: "hidden_field", id: "view_department"}, {dom_type: "hidden_field", id: "manage_department"}, {dom_type: "hidden_field", id: "delete_department"}, {dom_type: "hidden_field", id: "manage_cost"}, {dom_type: "hidden_field", id: "edit_service_catalog"}, {dom_type: "hidden_field", id: "delete_service_catalog"}, {dom_type: "hidden_field", id: "manage_change_lifecycle"}, {dom_type: "hidden_field", id: "manage_closure_rules"}, { dom_type: "hidden_field", id: "schedule_tickets"}, {dom_type: "hidden_field", id: "manage_agent_availability"}, {dom_type: "hidden_field", id: "manage_status_page_configs"}, {dom_type: "hidden_field", id: "manage_fields_and_tags" }, {dom_type: "hidden_field", id: "manage_business_calendars_and_sla_policies" }, {dom_type: "hidden_field", id: "manage_customer_satisfaction_surveys" }, {dom_type: "hidden_field", id: "configure_gamification" }, {dom_type: "hidden_field", id: "manage_sandbox", feature: "sandbox_display" }, {dom_type: "hidden_field", id: "manage_credentials" }, {dom_type: "hidden_field", id: "manage_audit_logs", feature: "audit_log" }, {dom_type: "hidden_field", id: "configure_alert_management", feature: "alert_management" }, {dom_type: "hidden_field", id: "view_schedules", feature: "oncall_scheduling" }, {dom_type: "hidden_field", id: "manage_schedules", feature: "oncall_scheduling" }, {dom_type: "hidden_field", id: "configure_financial_management" }, {dom_type: "check_box", id: "manage_account"}]}]
    parent = "admin"
    role = @account.roles.new
    instance_variable_set(:@role, role)
    response = process_children(element, parent, false)
    response.should =~ /manage_workspaces_and_agents/

  end

  it 'should add new permissions for ESM feature enabled accounts' do

    @account.add_feature(:workflow)
    @account.add_feature(:alert_management)
    role = @account.roles.new
    instance_variable_set(:@role, role)
    response = build_role_form
    puts response
    response.should =~ /manage_fields_and_tags/
    response.should =~ /manage_business_calendars_and_sla_policies/
    response.should =~ /manage_customer_satisfaction_surveys/
    response.should =~ /configure_gamification/
    response.should =~ /manage_sandbox/
    response.should =~ /manage_credentials/
    response.should =~ /configure_alert_management/
    response.should =~ /manage_audit_logs/
    response.should =~ /configure_financial_management/
  ensure

  end

  it 'should show new ocs analytics permissions for ESM feature enabled accounts' do

    role = @account.roles.new
    instance_variable_set(:@role, role)
    response = build_role_form
    expect(response).to include('analytics_view_oncall')
    expect(response).to include('analytics_edit_oncall')
    expect(response).to include('analytics_manage_oncall')
  ensure

  end

  context 'check for solution article privilege' do
    it 'should show new solution article generator permissions when flag is enabled' do
      allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:solution_article_generator?).and_return(true)
      allow_any_instance_of(FreddyConfigs).to receive(:sa_generator_enabled?).and_return(true)
      role = @account.roles.new
      instance_variable_set(:@role, role)
      response = build_role_form
      expect(response.include?('solution_article_generator')).to eq(true)
    end

    it 'should not show new solution article generator permissions when flag is not enabled' do
      allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(false)
      role = @account.roles.new
      instance_variable_set(:@role, role)
      response = build_role_form
      expect(response.include?('solution_article_generator')).to eq(false)
    end
  end
end
