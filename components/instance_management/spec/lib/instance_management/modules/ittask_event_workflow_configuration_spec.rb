# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::IttaskEventWorkflowConfiguration, instance_management: true do
  include TicketHelper
  include WorkflowsHelper
  include Catalog::ItemHelper

  before(:each) do
    @account = @source_account
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'IttaskEventWorkflowConfiguration', _partial_status: false, _dependencies: false, global: true, versioning_enabled_module: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should return blank value for none dropdown' do
    @account = Account.current
    module_handler = InstanceManagement::Modules::IttaskEventWorkflowConfiguration.new
    module_handler.evaluate_on = 'task'
    value = module_handler.resolve_field_value('', 'cf_drop__1')
    expect(value).to be_eql('')
  end

  it 'should raise error for invalid field name' do
    @account = Account.current
    module_handler = InstanceManagement::Modules::IttaskEventWorkflowConfiguration.new
    module_handler.evaluate_on = 'task'
    allow(module_handler).to(receive(:module_fields_list)).and_return([])
    expect { module_handler.resolve_field_value('test', 'cf_invalid_test') }.
      to(raise_error(InstanceManagement::Exceptions::MissingDependencyException))
  end

  it 'should fetch choices config of its parent entity' do
    obj = InstanceManagement::Modules::IttaskEventWorkflowConfiguration.new
    obj.evaluate_on = :ticket
    expect(obj.field_choice_module_type).to be_eql(:TicketPicklistConfiguration)
    obj.evaluate_on = :problem
    expect(obj.field_choice_module_type).to be_eql(:ProblemPicklistConfiguration)
    obj.evaluate_on = :change
    expect(obj.field_choice_module_type).to be_eql(:ChangePicklistConfiguration)
    obj.evaluate_on = :release
    expect(obj.field_choice_module_type).to be_eql(:ReleasePicklistConfiguration)
    obj.evaluate_on = nil
    expect(obj.field_choice_module_type).to be_eql('Itil::ItTaskFormFieldChoiceConfiguration'.to_sym)
  end

  it 'should resolve task fields in add_task_action' do
    module_handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    dp1 = create_task_dropdown_field
    dp2 = create_task_dropdown_field
    date_f = create_task_date_field
    node_hash = {
      "#{dp1.api_name}" => dp1.choices.first.api_name,
      "#{dp2.api_name}" => 'test',
      "#{date_f.api_name}" => 'test'
    }.with_indifferent_access
    default_field = Account.current.ticket_task_form.fields.detect { |f| f unless f.custom? }
    allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return([default_field, dp1, dp2, date_f])
    expect(module_handler.safe_send(:resolve_task_custom_fields, node_hash).keys).to be_eql([dp1.name.to_sym, dp2.name.to_sym, date_f.name.to_sym])
  end

  it 'should throw error in resolve task fields in add_task_action' do
    module_handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    node_hash = {
      'field1' => 'test'
    }.with_indifferent_access

    allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return([])
    expect { module_handler.safe_send(:resolve_task_custom_fields, node_hash) }.
      to(raise_error(InstanceManagement::Exceptions::MissingDependencyException))
  end

  it 'Should transform and resolve task fields in reader node' do
    bo = create_business_object
    field = create_task_date_field
    node_hash = { additional_config: {task_parent_id: 1},
                  data: { all: [{ name: 'reporting_manager',
                                  operator: 'is',
                                  parent_value: 'task_fields',
                                  value: field.name,
                                  field_type: 'custom_dropdown' }],
                          evaluate_on: bo.id,
                          order_by: 'DESC',
                          sort_by: 'bo_updated_at',
                          evaluate_type: 'custom_objects',
                          label_id: '1' },
                  label: 'Read from datefield',
                  wf_node: 60_001 }
    obj = IttaskEventWorkflowTransformer.new
    obj.node_context_data = {}
    obj.parent_entity = 'ticket'
    allow_any_instance_of(Itil::ItTaskFormField).to receive(:default_field?).and_return(false)
    node_hash = obj.transform_reader_node(node_hash)
    expect(node_hash[:data][:all].first[:value]).to eq(field.im_api_name)
    resolve_obj = InstanceManagement::Modules::IttaskEventWorkflowConfiguration.new
    resolve_obj.parent_entity = 'ticket'
    node_hash = resolve_obj.resolve_reader_node(node_hash)
    expect(node_hash[:data][:all].first[:value]).to eq(field.name)
  end

  it 'should validate resolve_field_value method' do
    dropdown = create_task_dropdown_field
    module_handler = InstanceManagement::Modules::IttaskEventWorkflowConfiguration.new
    module_transformer = IttaskEventWorkflowTransformer.new
    module_transformer.evaluate_on = 'task'
    module_transformer.parent_entity = 'ticket'
    module_handler.evaluate_on = 'task'
    module_handler.parent_entity = 'ticket'
    negative_one = '-1'

    result = module_transformer.transform_field_value(dropdown.choices.first.id, dropdown.api_name)
    expect(result).to eq(dropdown.choices.first.api_name)

    result = module_transformer.transform_field_value(negative_one, dropdown.api_name)
    expect(result).to eq(negative_one)

    result = module_handler.resolve_field_value(dropdown.choices.first.api_name, dropdown.api_name)
    expect(result).to eq(dropdown.choices.first.id)

    result = module_handler.resolve_field_value(negative_one, dropdown.api_name)
    expect(result).to eq(negative_one)
  end

  private

  def create_dep_fields_in_target_account
    @target_account.make_current
    ActsAsTenant.current_tenant = @target_account
    @target_workspace.make_current
    dropdown_field = create_task_dropdown_field
    @dropdown_label = nil
    dropdown_field.safe_send(:populate_configuration)
    date_field = create_task_date_field
    @date_label = nil
    date_field.safe_send(:populate_configuration)
  ensure
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account
  end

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

  def create_workflow(status, position = nil)
    dropdown_field = create_task_dropdown_field
    dropdown_field.safe_send(:populate_configuration)
    @dropdown_label = dropdown_field.label
    date_field = create_task_date_field
    date_field.safe_send(:populate_configuration)
    @date_label = date_field.label
    workflow_hash = {
      name: 'Task workflow', description: 'IM testing',
      status: status, position: position, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {
        task_parent_id: 1,
        1 => { c: '1', r: '1'},
        20001 => { c: '2', r: '1'},
        40001 => { c: '3', r: '1' },
        40002 => { c: '4', r: '1' }
      },
      events: [
        {
          wf_node: 1, data: {
            performer: {
              type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"
            },
            events: [
              { name: 'task_action', value: 'create' }
            ]
          },
          flow: { 1 => 20001, 20001 => { 1 => 40001 }, 40001 => 40002, 40002 => 40003, 40003 => 40004, 40004 => 40005 }, label: 'Task is created',
          nodes: [
            {
              label: 'Task fields.drop1 is first choice', wf_node: 20001,
              data: {all: [{evaluate_on: 'task', name: dropdown_field.name, operator: 'is', value: dropdown_field.id, field_type: 'custom_dropdown'}]}
            },
            {
              label: 'Set date as task fields.date', wf_node: 40001,
              data: {target: 'task', actions: [{name: date_field.name, date_field: true, date_only: true, value: Time.zone.now.to_fs(:db), parent_value: 'task'},  {name: 'status', value: '1'}, {name: 'status', value: '109'}]}
            },
            {
              label: 'Set priority as high', wf_node: 40002,
              data: {target: 'parent_ticket', actions: [
                {name: 'priority', value: '3'},
                { name: "add_task", title: 'test', workspace_id: 2, note: 'asasas', group_belongs: '', assign_to: '', notify_before: '', due_in: '1800', add_task0: "test", identity: 'add_task0', custom_field: { dropdown_field.name => dropdown_field.choices.first.id, Faker::Name.name => Faker::Lorem.paragraph } },
                {name: 'status', value: '4'}, {name: 'status', value: '109'} ]}
            },
            {
              label: 'Set priority as high', wf_node: 40003,
              data: {target: 'parent_change', actions: [
                {name: 'status', value: '4'}, {name: 'status', value: '109'},
                { name: "add_task", title: 'testing', note: 'asasas', group_belongs: '', assign_to: '', notify_before: '', due_in: '1800', add_task1: "testing", identity: 'add_task1' }
                ]}
            },
            {
              label: 'Set priority as high', wf_node: 40004,
              data: {target: 'parent_release', actions: [ {name: 'status', value: '4'}, {name: 'status', value: '109'} ]}
            },
            {
              label: 'Set priority as high', wf_node: 40005,
              data: {target: 'parent_problem', actions: [ {name: 'status', value: '1'}, {name: 'status', value: '109'} ]}
            }
          ]
        }
      ]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def create_task_dropdown_field
    choice1_name = 'First Choice'
    choice2_name = 'Second Choice'
    field_data = {
      label: @dropdown_label || Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: [
        {
          internal_name: choice1_name,
          value: choice1_name,
          position: 1
        },
        {
          internal_name: choice2_name,
          value: choice2_name,
          position: 2
        }
      ]
    }

    Account.current.ticket_task_form.create_field(field_data, true)
  end

  def create_business_object(**overrides)
    Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = (overrides[:lego_entity_id] or Faker::Number.number(digits: 6))
      business_object.title = (overrides[:title] or Faker::Lorem.characters(number: 10))
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.workspace_id = overrides[:workspace_id] if overrides[:workspace_id]
      business_object.save
    end
  end

  def create_task_date_field
    field_data = {
      label: @date_label || Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: []
    }

    Account.current.ticket_task_form.create_field(field_data, true)
  end

  def model_for_api_name(name = nil)
    prev_user = User.current
    User.reset_current
    wf_obj = Object.new.extend(WorkflowsHelper)
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ittask'], name: name }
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
    Workspace.current.ws_workflows.all_event_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
