# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../components/software/spec/spec_helper'
describe Admin::ApplicationUserWorkflowsController do
  include Software::ApplicationsTestHelper
  include WorkflowsHelper
  include Itil::AdminHelper
  include WorkspaceHelper

  setup :activate_authlogic
  let(:workflows_type) { 'applicationuser_workflows'.freeze }
  let(:module_name) { 'application_user'.freeze }

  before(:each) do
    login_admin
    app_name = 'Box'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    @workflow1 = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['applicationuser'] })

    workflow_hash = {
      name: 'Send email to low usage Box software users', description: 'Software user workflow testing',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['applicationuser'], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Run daily at 12:00 AM',
                 nodes: [
                   {wf_node: 20001, label: 'Software fields.software name includes any box - box config', data: { all: [
                     { evaluate_on: :application, name: :software_name, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: [app.id], subconditions: { app.id => [{ name: "status_#{app.id}", operator: :is, value: 'Inactive', field_type: :custom_dropdown }] }, getter: :application_field  },
                     { evaluate_on: :application_user, name: :usage, multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Usage %', operator: :less_than, value: '30' }] }
                   },
                   { wf_node: 40001 , label: 'send email to', flow: {}, data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
    @workflow_with_first_cond = create_consolidated_workflow(workflow_hash)
    @webreq_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['applicationuser'] })
    @webreq_workflow.reload
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
  end

  it_should_behave_like :AutomatorActions, {slack_pagerduty: false, scheduled_workflow: true}
  it_should_behave_like :SubflowValidations, { current_module_id: 8, slack_pagerduty: false }
  it_should_behave_like :LoopSubflowValidations, { current_module_id: 8 }

  it 'should fetch custom fields for application module type' do
    app_name = 'Zoom'
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    usage_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app.lookup_name]
    get :fetch_mod_custom_fields, format: :json, params: { mod: 'application', mod_id: app.id }
    parsed_response = JSON.parse(response.body)
    response_keys = parsed_response.map { |item| item['name'] }
    usage_keys = usage_columns.keys.map { |key| "#{key}_#{app.id}" }
    expect(response_keys).to match_array(usage_keys)
    # Covering the case where the module type is not application
    get :fetch_mod_custom_fields, format: :json, params: { mod: 'something', mod_id: app.id }
  end

  it 'should edit condition node with sub-conditions' do
    @workflow_with_first_cond.reload
    get :node_info, format: :json, params: { id: @workflow_with_first_cond.id, wf_node: 20001, stage_id: 1 }
    response_data = JSON.parse(response.body)['item']['data']['all'][0]['subconditions'].first[1]['choices']
    expect(response_data).not_to be_nil
    expect(response_data).not_to be_empty
    # Null scenario for coverage
    controller.send(:edit_subconditions_data, '')
  end

  it 'should render app fields' do
    app_name = 'Slack'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    workflow_node_data = [
                     { evaluate_on: :application, name: :software_name, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: [app.id], subconditions: { app.id => [{ name: "status_#{app.id}", operator: :is, value: 'Inactive', field_type: :custom_dropdown }] }, getter: :application_field  },
                     { evaluate_on: :application, name: :status, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Status', operator: :is, value: '1', getter: :application_field },
                      { evaluate_on: :application, name: :category, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Category', operator: :is, value: '5266', getter: :application_field },
                      { evaluate_on: :application, name: :type, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Type', operator: :is, value: '2', getter: :application_field },
                      { evaluate_on: :application, name: :users_count, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.User Count', operator: :is, value: '0', getter: :application_field },
                      { evaluate_on: :application, name: :installations_count, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Installation Count', operator: :is, value: '0', getter: :application_field },
                      { evaluate_on: :application, name: :contract_value, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Contract Value', operator: :is, value: '10', field_type: :cost, getter: :application_field },
                      { evaluate_on: :application, name: :source, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Sources', operator: :is, value: '39593', getter: :application_field },
                      { evaluate_on: :application, name: :managed_by, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Managed By (Email)', operator: :is, value: '354691', getter: :application_field },
                      { evaluate_on: :application, name: :publisher, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Publisher', operator: :is, value: '12097', getter: :application_field }
                     ]
    workflow_hash = {
      name: 'Send email to low usage Slack software users', description: 'Software user workflow testing',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[:applicationuser], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Run daily at 12:00 AM',
                 nodes: [
                   { wf_node: 20001, label: 'Software fields.software name includes any Slack - config', data: { all: workflow_node_data } },
                   { wf_node: 40001 , label: 'send email to', flow: {}, data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
    @workflow_with_all_app_fields = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: @workflow_with_all_app_fields.id, wf_node: 20001, stage_id: 1 }
    response_data = JSON.parse(response.body)
    expect(response_data['item']['data']['all'].map { |cond| cond['name'] }).to be_eql(workflow_node_data.map { |node| node[:name].to_s })
    response_data.to_s
  end

  it 'should render app user fields' do
    app_name = 'Slack'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    workflow_node_data = [
                      { evaluate_on: :application, name: :software_name, parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: [app.id], subconditions: { app.id => [{ name: "status_#{app.id}", operator: :is, value: 'Inactive', field_type: :custom_dropdown }] }, getter: :application_field  },
                      { evaluate_on: :application_user, name: :user_name, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.User Name', operator: :is, value: 'Support' },
                      { evaluate_on: :application_user, name: :user_email, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.User Email', operator: :is, value: 'legionqa1@gmail.com' },
                      { evaluate_on: :application_user, name: :usage_percentage, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Usage %', operator: :is, value: '10' },
                      { evaluate_on: :application_user, name: :user_department_id, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Department Name', operator: :includes_any, value: ['15921'] },
                      { evaluate_on: :application_user, name: :user_staleness_value, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.State', operator: :is, value: '0' },
                      { evaluate_on: :application_user, name: :source_id, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Source', operator: :is, value: '1' },
                      { evaluate_on: :application_user, name: :first_used, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.First Seen', operator: :exactly_ago, value: '10' },
                      { evaluate_on: :application_user, name: :last_used, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Last Seen', operator: :exactly_ago, value: '20' },
                      { evaluate_on: :application_user, name: :allocated_date, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Assigned Date', operator: :exactly_ago, value: '20' },
                      { evaluate_on: :application_user, name: :contract, parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Contract', operator: :includes_any, value: ['8276'] }
                     ]
    workflow_hash = {
      name: 'Send email to low usage Slack software users', description: 'Software user workflow testing',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[:applicationuser], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Run daily at 12:00 AM',
                 nodes: [
                   { wf_node: 20001, label: 'Software fields.software name includes any Slack - config', data: { all: workflow_node_data } },
                   { wf_node: 40001 , label: 'send email to', flow: {}, data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
    @workflow_with_all_app_user_fields = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: @workflow_with_all_app_user_fields.id, wf_node: 20001, stage_id: 1 }
    response_data = JSON.parse(response.body)
    expect(response_data['item']['data']['all'].map { |cond| cond['name'] }).to be_eql(workflow_node_data.map { |node| node[:name].to_s })
    response_data.to_s
  end

  it 'should build query for app user fields' do
    app_name = 'Slack'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    user_name = 'Support'
    workflow_node_data = [
                      { evaluate_on: 'application', name: 'software_name', parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: [app.id], getter: :application_field },
                      { evaluate_on: 'application_user', name: 'user_name', parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.User Name', operator: :is, value: user_name },
                      { evaluate_on: 'application_user', name: 'source_id', parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Source', operator: :is, value: '1' }
                     ]
    workflow_hash = {
      name: 'Send email to low usage Slack software users', description: 'Software user workflow testing',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[:applicationuser], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Run daily at 12:00 AM',
                 nodes: [
                   { wf_node: 20001, label: 'Software fields.software name includes any Slack - config', data: { all: workflow_node_data } },
                   { wf_node: 40001 , label: 'send email to', flow: {}, data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
    @workflow_with_all_app_user_fields = create_consolidated_workflow(workflow_hash)
    expected_condition = ['cmdb_applications.id IN (?) and users.name = ?', [app.reload.id], user_name]
    actual_condition = @workflow_with_all_app_user_fields.nodes.first.filter_query
    expect(expected_condition).to eq(actual_condition)
  end

  it 'should build query for app user fields with subcondition' do
    app_name = 'Slack'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    app.sources = [src]
    app.save
    user_name = 'Support'
    subcondition = 'Full Member'
    workflow_node_data = [
      { evaluate_on: 'application', name: 'software_name', parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: [app.id], getter: :application_field, subconditions: { "#{app.id}" => [{ name: "user_type_#{app.id}", operator: 'is', value: subcondition, field_type: 'custom_dropdown' }]}},
      { evaluate_on: 'application_user', name: 'user_name', parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.User Name', operator: :is, value: user_name },
      { evaluate_on: 'application_user', name: 'source_id', parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.Source', operator: :is, value: '1' }
    ]
    workflow_hash = {
      name: 'Send email to low usage Slack software users', description: 'Software user workflow testing',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[:applicationuser], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' }},
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Run daily at 12:00 AM',
                 nodes: [
                   { wf_node: 20001, label: 'Software fields.software name includes any Slack - config', data: { all: workflow_node_data } },
                   { wf_node: 40001 , label: 'send email to', flow: {}, data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
    @workflow_with_all_app_user_fields = create_consolidated_workflow(workflow_hash)
    expected_condition = ['cmdb_applications.id IN (?) and cmdb_application_user_additional_data.df_string_01 = ? and users.name = ?', [app.id], subcondition, user_name]
    actual_condition = @workflow_with_all_app_user_fields.nodes.first.filter_query
    expect(expected_condition).to eq(actual_condition)
  end
end
