# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::AssetScheduleWorkflowConfiguration, instance_management: true do
  include WorkflowsHelper

  it_should_behave_like :ConfigurationActions, { module_name: 'AssetScheduleWorkflowConfiguration', _partial_status: false, _dependencies: false, global: true, versioning_enabled_module: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    create_workflow(Workflow::STATES[:active], 2)
  end

  def expected_keys
    %i[name description additional_config subflow_defs events last_updated_user_id module_id parent_id status workflow_type child_workflow position activated_at activated_by deactivated_at deactivated_by]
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
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                   wf_node: 1, data: { schedule_data: { "timezone" => "American Samoa", "type" => 10001, "hour" => 0, "minute" => 0 } },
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
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ittask'], name: name, workflow_type: Workflow::SCHEDULE_TYPES[:daily] }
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
    Workspace.current.ws_workflows.all_scheduled_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
