# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ReleaseEventWorkflowConfiguration, instance_management: true do
  include WorkflowsHelper

  before(:each) do
    @account = @source_account
    @account.all_release_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'ReleaseEventWorkflowConfiguration', _partial_status: false, _dependencies: false, global: true, versioning_enabled_module: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'Should transform and resolve status fields' do
    tranform_obj = ReleaseEventWorkflowTransformer.new
    resolve_obj = InstanceManagement::Modules::ReleaseEventWorkflowConfiguration.new
    tranform_obj.evaluate_on = 'associated_changes'
    resolve_obj.evaluate_on = 'associated_changes'
    status = Workspace.current.change_status_values_from_cache.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
    expect(resolve_obj.resolve_status_value('test')).to eq('test') # fallback

    tranform_obj.evaluate_on = 'release'
    resolve_obj.evaluate_on = 'release'
    status = Workspace.current.release_status_values_from_cache.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)

    tranform_obj = ProblemEventWorkflowTransformer.new
    resolve_obj = InstanceManagement::Modules::ProblemEventWorkflowConfiguration.new
    tranform_obj.evaluate_on = 'associated_tickets'
    resolve_obj.evaluate_on = 'associated_tickets'
    status = Account.current.ticket_statuses.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
    expect(resolve_obj.resolve_status_value('test')).to eq('test') # fallback

    tranform_obj.evaluate_on = 'problem'
    resolve_obj.evaluate_on = 'problem'
    status = Workspace.current.problem_status_values_from_cache.first
    expect(tranform_obj.transform_status_value(status.status_id)).to eq(status.api_name)
    expect(resolve_obj.resolve_status_value(status.api_name)).to eq(status.status_id)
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
    workflow_hash = {
      name: 'Set priority as high', description: 'IM testing',
      status: status, position: position, module_id: Workflow::WF_MODULES_LIST['release'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                   nodes: [
                           {
                               label: 'priority is low', wf_node: 20001,
                               data: {all: [{name: 'priority', operator: 'is', value: Itil::ReleaseConstants::PRIORITY_TOKEN_BY_KEY.invert[:low]}]}
                           },
                           {
                               label: 'priority as high', wf_node: 40001,
                               data: {target: 'change', actions: [{name: 'priority', value: Itil::ReleaseConstants::PRIORITY_TOKEN_BY_KEY.invert[:high]}]}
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
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['release'], name: name }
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
    Workspace.current.ws_workflows.all_event_workflows.where(module_id: Workflow::WF_MODULES_LIST['release']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
