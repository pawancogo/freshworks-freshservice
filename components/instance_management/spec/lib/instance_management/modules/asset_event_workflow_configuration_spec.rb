# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::AssetEventWorkflowConfiguration, instance_management: true do
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'AssetEventWorkflowConfiguration', _partial_status: false, _dependencies: false, global: false, versioning_enabled_module: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'Should transform and resolve custom dropdown field' do
    field = create_ci_type_field({ field_type: 'custom_dropdown' })
    type = create_ci_type
    field.ci_type = type
    field.safe_send(:set_api_name)
    field.save!
    tranform_obj = AssetEventWorkflowTransformer.new
    tranform_obj.ci_type = type
    expect(tranform_obj.safe_send(:transform_event_field_name, field.name, false)).to eq(field.api_name)
    expect(tranform_obj.safe_send(:transform_event_field_name, 'status', false)).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('status'))

    resolve_obj = InstanceManagement::Modules::AssetEventWorkflowConfiguration.new
    resolve_obj.ci_type = type
    expect(resolve_obj.safe_send(:resolve_event_field_name, field.api_name, false)).to eq(field.name)
    expect(resolve_obj.safe_send(:resolve_event_field_name, 'status', false)).to eq('status')
  end

  it 'should test the transform and resolve source logic' do
    cmdb_source = Account.current.cmdb_config_item_sources.last

    result = AssetEventWorkflowTransformer.new.safe_send(:transform_source_value, cmdb_source.id)
    expect(cmdb_source.value).to eq(result)

    result = AssetEventWorkflowTransformer.new.safe_send(:transform_source_value, Faker::Name.name)
    expect(result.blank?).to eq(true)

    result = InstanceManagement::Modules::AssetEventWorkflowConfiguration.new.safe_send(:resolve_source_value, cmdb_source.value)
    expect(cmdb_source.id).to eq(result)

    invalid_value = Faker::Name.name
    result = InstanceManagement::Modules::AssetEventWorkflowConfiguration.new.safe_send(:resolve_source_value, invalid_value)
    expect(result).to eq(invalid_value)
  end

  it 'should transform asset_state, product, vendor in workflow nodes' do
    prev_account = Account.current
    @source_account.make_current
    @account = Account.current
    @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    source_hardware_type = Cmdb::CiType.hardware
    source_asset_state = Account.current.ci_type_fields.where(ci_type_id: source_hardware_type.id).find_by(field_type: 'default_asset_state')
    source_product = Account.current.ci_type_fields.where(ci_type_id: source_hardware_type.id).find_by(field_type: 'default_product')
    source_vendor = Account.current.ci_type_fields.where(ci_type_id: source_hardware_type.id).find_by(field_type: 'default_vendor')
    product_name = Faker::Lorem.characters(number: 30)
    product = create_itil_product(name: product_name, ci_type_id: source_hardware_type.id)
    vendor_name = Faker::Lorem.characters(number: 30)
    vendor = create_itil_vendor(product.id, name: vendor_name)

    workflow_hash = {
      name: Faker::Name.name, description: 'IM testing',
      status: 1, position: nil, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: source_hardware_type.id, 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      workspace_id: Workspace.current.display_id,
      events: [{
                   wf_node: 1, data: { events: [{ "name": source_asset_state.name, "from": "--", "to": "--"}, {"name": source_product.name, "from": product.id, "to": rand(1..1000)}, {"name": source_vendor.name, "from": vendor.id, "to": rand(1..1000)}, {"name": Faker::Lorem.characters(number: 10), "from": "--", "to": rand(1..1000)}]},
                   workspace_id: Workspace.current.display_id,
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Asset Type changed',
                   nodes: [
                           {
                              label: 'Asset fields.asset type is hardware ', wf_node: 20001,
                              data: {all: [{
                                evaluate_on: 'asset',
                                field_type: "custom_dropdown",
                                getter: 'custom_field',
                                name: source_asset_state.name,
                                operator: 'is',
                                parent_value: '',
                                multilevel_key: 'Asset Fields',
                                multilevel_label: 'Asset Fields.Asset State',
                                value: Account.current.ci_asset_states.first.state_id
                              }]}
                           },
                           {
                               label: 'Set department as it', wf_node: 40001,
                               data: {target: 'asset', actions: [{ name: source_asset_state.name, value: Account.current.ci_asset_states.last.state_id, setter: 'custom_field' },
                                                                 {name: source_product.name, value: product.id, field_type: "custom_dropdown", setter: "custom_field"},
                                                                 {name: source_vendor.name, value: vendor.id, field_type: "custom_dropdown", setter: "custom_field"},
                                                                 {name: source_vendor.name, value: rand(1..1000), field_type: "custom_dropdown", setter: "custom_field"},
                                                                 {name: source_vendor.name, value: nil, field_type: "custom_dropdown", setter: "custom_field"}]}
                           }
                      ]
               }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    model_hash = described_class.new.export(workflow.reload)
    @target_account.make_current
    @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    @account = Account.current
    target_hardware_type = Cmdb::CiType.hardware
    ActsAsTenant.current_tenant = Account.current
    t_prod = create_itil_product(name: product_name, ci_type_id: target_hardware_type.id)
    create_itil_vendor(t_prod.id, name: vendor_name)
    described_class.new.import(nil, workflow.api_name, model_hash)
  ensure
    @account = prev_account.make_current
    ActsAsTenant.current_tenant = nil
  end

  private

  def successful_import_model
    create_workflow(Workflow::STATES[:active], 2)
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
    hardware_type = Cmdb::CiType.hardware
    workflow_hash = {
      name: Faker::Name.name, description: 'IM testing',
      status: status, position: position, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: hardware_type.id, 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      workspace_id: Workspace.current.display_id,
      events: [{
                   wf_node: 1, data: { events: ["name": "asset_action", "value": "create"] },
                   workspace_id: Workspace.current.display_id,
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Asset Type changed',
                   nodes: [
                           {
                              label: 'Asset fields.asset type is hardware ', wf_node: 20001,
                              data: {all: [{
                                name: 'ci_type_id',
                                operator: 'is',
                                parent_value: '',
                                multilevel_key: 'Asset Fields',
                                multilevel_label: 'Asset Fields.Asset Type',
                                value: hardware_type.id
                              }]}
                           },
                           {
                               label: 'Set department as it', wf_node: 40001,
                               data: {target: 'asset', actions: [{ name: 'department_id', value: Itil::Department.find_by(name: 'IT').id }]}
                           }
                      ]
               }]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def model_for_api_name(name = nil)
    prev_user = User.current
    User.reset_current
    wf_obj = Object.new.extend(WorkflowsHelper)
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['configitem'], name: name }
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
    Workspace.current.ws_workflows.all_event_workflows.where(module_id: Workflow::WF_MODULES_LIST['configitem']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
