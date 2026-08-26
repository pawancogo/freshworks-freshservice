# frozen_string_literal: true

# Admin::TaskWorkflowsController#module_subflows_scope (subflows(super(...))) — kept out of
# task_workflows_controller_spec.rb (slow-spec CI threshold on that file).
require 'spec_helper'
require_relative '../../support/routes_helper'

describe Admin::TaskWorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include ItamSpecHelper

  before(:each) { login_admin }

  before_all do
    @account.features.workflow.create
  end

  around do |example|
    previous_tenant = ActsAsTenant.current_tenant
    @account.make_current
    ActsAsTenant.current_tenant = @account
    Account.current.features.subflows.create unless Account.current.features_included?(:subflows)
    Account.current.enable_er_subflows!
    example.run
  ensure
    ActsAsTenant.current_tenant = previous_tenant
  end

  it 'module_subflows_scope wraps super with subflows() for task_parent_id (task_workflows_controller.rb:30)' do
    task_module_id = Workflow::WF_MODULES_LIST['ittask']
    parent = create_workflow(
      account_id: @account.id,
      module_id: task_module_id,
      additional_config: { task_parent_id: 1 },
      name: Faker::Lorem.unique.sentence(word_count: 3)
    )
    controller = Admin::TaskWorkflowsController.new
    controller.instance_variable_set(:@workflow, parent)
    sf_included = create_workflow(
      account_id: @account.id,
      module_id: task_module_id,
      workflow_type: Workflow::TYPES[:subflow],
      status: Workflow::STATES[:active],
      name: Faker::Lorem.unique.sentence(word_count: 2),
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      additional_config: { task_parent_id: 1 }
    )
    sf_excluded = create_workflow(
      account_id: @account.id,
      module_id: task_module_id,
      workflow_type: Workflow::TYPES[:subflow],
      status: Workflow::STATES[:active],
      name: Faker::Lorem.unique.sentence(word_count: 2),
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      additional_config: { task_parent_id: 1 }
    )
    scope = controller.send(:module_subflows_scope, [sf_included.id, sf_excluded.id], [sf_excluded.id])
    expect(scope.ids).to contain_exactly(sf_included.id)
  end
end
