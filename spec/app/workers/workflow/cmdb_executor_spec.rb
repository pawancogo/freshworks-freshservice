# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/app/workers/workflow/shared_examples/base_executor_spec.rb')
RSpec.describe Workflow::Scheduled::CmdbExecutor do

  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper
  include Cmdb::CmdbTestHelper

  include_examples :BaseExecutor, { module_name: 'configitem' }
  include_examples :ScheduledWorkflowBehavioral, { module_name: 'configitem' }

  setup :activate_authlogic
  module_id = Workflow::WF_MODULES_LIST['configitem']
  let(:module_name) { 'configitem' }

  before(:each) do
    login_admin
  end

  before_all do
    @account = Account.find(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create
  end

  def entity_args
    return { ci_type_id: @ci_type.id } if @ci_type.present?
    @ci_type = create_ci_type
    [%w[priority custom_number number integer_ci_05], %w[status custom_text text string_ci_50]].each do |field_name, field_type, col_type, column_name|
      ci_type_field = create_ci_type_field({ ci_type_id: @ci_type.id, field_type: field_type, col_type: col_type, column_name: column_name, label: field_name })
      ci_type_field.name = field_name
      ci_type_field.save!
    end
    { ci_type_id: @ci_type.id }
  end

  def create_schedule_workflow(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_hash(workspace_id, module_id, 'asset', entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  context 'Scheduled Workflow functional tests - configitem' do
    it 'method - table_name' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      inputs = [1, 2, 3, nil]
      inputs.each do |input|
        expect(executor.send(:table_name, input)).to eq('cmdb_config_items')
      end
    end
    it 'method - feature_enabled?' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      inputs = [[Workflow::WfBase.new, true], [nil, true]]
      inputs.each do |input, expected|
        expect(executor.send(:feature_enabled?, input)).to eq(expected)
      end
    end
    it 'method - fetch_ci_type_ids' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      inputs = [[nil]]
      inputs.each do |input|
        expect { executor.send(:fetch_ci_type_ids, input) }.to raise_error(NoMethodError)
      end
    end
    it 'method - assets_list' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:configitem])
      inputs = [[Workspace.current, workflow, 0, 10]]
      inputs.each do |input|
        expect(executor.send(:assets_list, *input)).to all(be_a(Cmdb::ConfigItem))
      end
    end
    it 'method - assets_list_all' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:configitem])
      inputs = [[Workspace.current, workflow, 10]]
      inputs.each do |input|
        expect(executor.send(:assets_list_all, *input)).to all(be_a(Cmdb::ConfigItem))
      end
    end
    it 'method - evaluate_on_list_select' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:configitem])
      inputs = [[Workspace.current, workflow, 0, 100]]
      inputs.each do |input|
        expect(executor.send(:evaluate_on_list_select, *input)).to all(be_a(Cmdb::ConfigItem))
      end
      error_inputs = [[Workspace.current, nil, 0, 100]]
      error_inputs.each do |input|
        expect { executor.send(:evaluate_on_list_select, *input) }.to raise_error(NoMethodError)
      end
    end
    it 'method - evaluate_on_list_count' do
      executor = Workflow::Scheduled::CmdbExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:configitem])
      inputs = [[Workspace.current, workflow]]
      inputs.each do |input|
        expect(executor.send(:evaluate_on_list_count, *input)).to be >= 0
      end
      error_inputs = [[Workspace.current, nil], [nil, nil]]
      error_inputs.each do |input|
        expect { executor.send(:evaluate_on_list_count, *input) }.to raise_error(NoMethodError)
      end
    end

    it 'should apply Asset type condition based on selected Asset type' do
      ws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      workflow = Workflow::WfBase.new.tap do |w|
        w.account_id = @account.id
        w.name = Faker::Lorem.characters(number: 10)
        w.description = Faker::Lorem.characters(number: 10)
        w.status = Workflow::STATES[:draft]
        w.workflow_type = Workflow::TYPES[:scheduled]
        w.module_id = Workflow::WF_MODULES_LIST[:configitem]
        w.additional_config = {asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID}
        w.workspace_id = Workspace.primary_workspace_display_id
      end

      executor = Workflow::Scheduled::CmdbExecutor.new

      expect(executor.safe_send(:assets_list, ws, workflow, 0, 300).to_sql).not_to include('ci_type_id')
      expect(executor.safe_send(:assets_list_all, ws, workflow, 0).to_sql).not_to include('ci_type_id')

      workflow.additional_config = {asset_type_id: Faker::Number.number(digits: 2).to_i}
      expect(executor.safe_send(:assets_list, ws, workflow, 0, 300).to_sql).to include('ci_type_id')
      expect(executor.safe_send(:assets_list_all, ws, workflow, 0).to_sql).to include('ci_type_id')
    end
  end
end
