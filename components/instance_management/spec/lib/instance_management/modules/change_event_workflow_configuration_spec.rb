# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ChangeEventWorkflowConfiguration, instance_management: true do
  include WorkflowsHelper
  include Itil::ItilModuleHelper
  include Itil::AdminHelper

  before(:each) do
    @account = @source_account
    @account.all_change_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeEventWorkflowConfiguration', _partial_status: false, _dependencies: false, global: true, versioning_enabled_module: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_choice_module_type" do
    module_handler = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
    expect(module_handler.send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  it "should return transform_send_email_to" do
    module_handler = ChangeEventWorkflowTransformer.new
    expect(module_handler.send(:transform_send_email_to, send_email_to_action)).to eq([:email_to, :email_cc, :email_bcc])
  ensure
  end

  it "should return resolve_send_email_to" do
    module_handler = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
    module_handler.send(:resolve_send_email_to, send_email_to_action)
  ensure
  end

  it "should resolve status value" do
    module_handler = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
    custom_field = Account.current.change_fields.first
    status = Account.current.change_statuses.new({ is_default: true, name: 'open1', status_id: 10, custom_field_id: custom_field.id})
    status.safe_send(:set_api_name)
    Itil::Status.upsert_all([status.attributes])
    status = Itil::Status.find_by(name: 'open1')
    allow_any_instance_of(InstanceManagement::Modules::ChangeEventWorkflowConfiguration).to(receive(:resolve).and_return(true))
    expect(module_handler.send(:resolve_status_value, status.api_name)).to eq(status.status_id)
    expect(module_handler.send(:resolve_status_value, "test")).to eq("test")
  ensure
    status&.delete
  end

  it 'should mark Change Type Change field as dependency in workflow condition' do
    test_instance = ChangeEventWorkflowTransformer.new
    node_data = {evaluate_on: 'change', name: 'change_type', parent_value: '', multilevel_key: 'Change Fields',
      multilevel_label: 'Change Fields.Change Type', operator: 'is', value: '2'}

    allow(test_instance).to receive(:transform_field_name).with('change_type').and_return('type')

    test_instance.safe_send(:transform_name_attr, node_data, :condition, 'change_type', entity_field: false, evaluate_on: 'change')
    expect(test_instance).to have_received(:transform_field_name).with('change_type')
  end

  it 'should mark Change Type Change field as dependency in workflow event' do
    test_instance = ChangeEventWorkflowTransformer.new

    allow(test_instance).to receive(:construct_dependency).and_return('type')

    out1 = test_instance.safe_send(:transform_event_field_name, 'change_type', true)
    out2 = test_instance.safe_send(:transform_event_field_name, 'change_type', false)

    expect(out1).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('change_type'))
    expect(out2).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('change_type'))

    expect(test_instance).to have_received(:construct_dependency).once
  end

  it 'should mark Change Type Change field as dependency in workflow event' do
    test_instance = ChangeEventWorkflowTransformer.new
    change_ct = create_custom_field('change', {field_type: 'custom_number', workspace_id: Workspace.current.display_id })
    Account.current.clear_change_fields_from_cache
    test_instance.safe_send(:transform_event_field_name, change_ct.column_name, true)
  end

  it 'Should transform and resolve status choices' do
    tranform_obj = ChangeEventWorkflowTransformer.new
    resolve_obj = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
    tranform_obj.evaluate_on = 'change'
    resolve_obj.evaluate_on = 'change'
    status = Workspace.current.change_status_values_from_cache.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
    allow(resolve_obj).to receive(:resolve).and_return(nil)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
    expect(resolve_obj.resolve_status_value('test')).to eq('test') # fallback
    allow(resolve_obj).to receive(:resolve).and_call_original

    tranform_obj.evaluate_on = 'associated_tickets'
    resolve_obj.evaluate_on = 'associated_tickets'
    status = Account.current.ticket_statuses.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)

    tranform_obj.evaluate_on = 'associated_problems'
    resolve_obj.evaluate_on = 'associated_problems'
    status = Workspace.current.problem_status_values_from_cache.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
  end

  it 'should resolve field name when default field is passed' do
    obj = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
    transformer_obj = ChangeEventWorkflowTransformer.new
    field = Account.current.change_fields.find_by(field_type: 'default_impact')
    allow_any_instance_of(Account).to(receive(:change_fields_rename?).and_return(true))
    expect(obj.field_column_name(field)).to eq('impact')
    expect(transformer_obj.field_column_name(field)).to eq('impact')
    field = Account.current.change_fields.find_by(field_type: 'default_department')
    expect(obj.field_column_name(field)).to be_nil
    allow_any_instance_of(InstanceManagement::Modules::ChangeEventWorkflowConfiguration).to(receive(:user_fields?).and_return(true))
    expect(obj.safe_send(:customizable_default_field, 'name')).to eq(false)
  end

  private

  def successful_import_model
    create_workflow(Workflow::STATES[:active], 1)
  end

  def expected_keys
    %i[name description additional_config events subflow_defs last_updated_user_id module_id parent_id status workflow_type child_workflow position activated_at activated_by deactivated_at deactivated_by]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_workflow(Workflow::STATES[:draft])
  end

  def versioning_enabled_module?
    true
  end

  def get_cab
    cab = Account.current.cabs.find_by(name: "Change Planning")
    cab_agent = cab.agents.first if cab.present?
    { cab.try(:id).to_s => [cab_agent.try(:id).to_s] }
  end

  def get_business_object_id
    Account.current.business_objects.find_by(title: 'Service Item Approvals')&.id
  end

  def create_workflow(status, position = nil)
    cab = create_itil_cab
    workflow_hash = {
      name: 'Set priority as high', description: 'IM testing',
      status: status, position: position, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 60001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 40002 => { c: '5', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
                   flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001, 40001 => 40002, 40002 => 40003 }, label: 'State changed',
                   nodes: [
                           {
                               label: 'priority is low', wf_node: 20001,
                               data: {all: [{name: 'priority', operator: 'is', value: Itil::Change::PRIORITY_TOKEN_BY_KEY.invert[:low]}]}
                           },
                           {
                              label: 'Read from service item approvals',
                              wf_node: 60001,
                              data: { all: [ { name: 'item_name', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' },
                                             { name: 'priority', operator: 'is', value: '1', field_type: 'custom_dropdown'},
                                             { name: 'item_name', operator: 'is', parent_value: 'service_request_fields', value: 'cf_disk_space', field_type: 'sr_custom', 'item_id': Account.current.catalog_items.first.id, field_id: '062a7bd5-932e-423f-91e4-910a8712a299' }
                                            ],
                              evaluate_on: get_business_object_id, evaluate_type: 'custom_objects', order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'}
                           },
                           {
                               label: 'priority as high', wf_node: 40001,
                               data: {target: 'change', actions: [ {name: 'priority', value: Itil::Change::PRIORITY_TOKEN_BY_KEY.invert[:high] },
                                                                   { name:'send_approval_mail', value:'approver', readers:[{'id' => 'R1', 'node_id' => 60001, 'value' => 'approver', 'name' => 'R1.Approver', 'parent' => 'reader' }] },
                                                                   { name: 'send_approval_mail', value: get_cab },
                                                                   {
                                                                      name: 'send_approval_mail',
                                                                      value: {
                                                                          "#{Account.current.cabs.first&.id}" => [
                                                                              "#{Account.current.agents.first.id}"
                                                                          ]
                                                                      },
                                                                      init_data: [
                                                                          {
                                                                              id: "#{Account.current.agents.first.id}",
                                                                              name: "Test S",
                                                                              email: "test.s@freshworks.com"
                                                                          }
                                                                      ]
                                                                    }
                                                                  ]
                                      }
                           },
                           {
                              label: 'send_email_to', wf_node: 40002,
                              data: {target: 'ticket', actions: [send_email_to_action(cab: cab)]}
                           },
                           {
                              label: 'set lookup field value in child ticket', wf_node: 40003,
                              data: {target: 'change', actions: [{ name: 'lf_bigint_03', value: '789', field_type: 'custom_lookup', setter: 'update_to_lf'}]}
                           }
                       ]
               }]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def send_email_to_action(cab: [])
    {
      name: 'send_email_to',
      email_to: {
        'user' => [],
        'rg_list' => [],
        'external_emails' => [],
        'lookup_data' => [],
        'cab' => cab
      },
      email_subject: 'send email to',
      email_body: ''
    }
  end

  def model_for_api_name(name = nil)
    prev_user = User.current
    User.reset_current
    wf_obj = Object.new.extend(WorkflowsHelper)
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['change'], name: name }
    ActsAsTenant.current_tenant = Account.current
    wf_obj.create_workflow(params)
  ensure
    prev_user&.make_current
  end

  def update_api_name_attribute(model)
    prev_user = User.current
    User.reset_current
    model.update(name: Faker::Name.name)
  ensure
    prev_user&.make_current
  end

  def model_scoper
    Workspace.current.ws_workflows.all_event_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
