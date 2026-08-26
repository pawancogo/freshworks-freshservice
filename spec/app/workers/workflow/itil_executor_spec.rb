# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/app/workers/workflow/shared_examples/base_executor_spec.rb')
RSpec.describe Workflow::Scheduled::ItilExecutor do

  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper

  %w[problem change release].each do |module_name|
    let(:module_name) { module_name }
    include_examples :BaseExecutor, { module_name: module_name }
    include_examples :ScheduledWorkflowBehavioral, { module_name: module_name }
  end

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  before_all do
    @account = Account.find(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.all_workflows.where(module_id: [Workflow::WF_MODULES_LIST['problem'], Workflow::WF_MODULES_LIST['change'], Workflow::WF_MODULES_LIST['release']]).destroy_all
    @account.features.workflow.create
    @modules_input = [['change', Itil::Change], ['problem', Itil::Problem], ['release', Itil::Release]]
  end

  def entity_args
    {}
  end

  context 'Scheduled Workflow functional tests - Itil' do
    it 'method - table_name' do
      executor = Workflow::Scheduled::ItilExecutor.new
      inputs = [[2, 'itil_problems'], [3, 'itil_changes'], [4, 'itil_releases'], [1, nil], [5, nil], [6, nil], [8, nil]]
      inputs.each do |input, expected|
        expect(executor.send(:table_name, input)).to eq(expected)
      end
    end
    it 'method - feature_enabled?' do
      executor = Workflow::Scheduled::ItilExecutor.new
      inputs = [[Workflow::WfBase.new, true], [nil, true]]
      inputs.each do |input, expected|
        expect(executor.send(:feature_enabled?, input)).to eq(expected)
      end
    end
    it 'method - evaluate_on_list' do
      executor = Workflow::Scheduled::ItilExecutor.new
      @modules_input.each do |module_name, expected|
        workflow = create_schedule_workflow(Workspace.current.id, Workflow::WF_MODULES_LIST[module_name])
        inputs = [[Workspace.current, workflow], [Workspace.current, workflow, 0, 10], [Workspace.current, workflow, nil, nil]]
        inputs.each do |input|
          expect(executor.send(:evaluate_on_list, *input)).to all(be_a(expected))
        end
      end
    end
    it 'method - evaluate_on_list_select' do
      executor = Workflow::Scheduled::ItilExecutor.new
      @modules_input.each do |module_name, expected|
        workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[module_name])
        inputs = [[Workspace.current, workflow, 0, 100]]
        inputs.each do |input|
          expect(executor.send(:evaluate_on_list_select, *input)).to all(be_a(expected))
        end
        error_inputs = [[Workspace.current, nil, 0, 100]]
        error_inputs.each do |input|
          expect { executor.send(:evaluate_on_list_select, *input) }.to raise_error(NoMethodError)
        end
      end
    end
    it 'method - evaluate_on_list_count' do
      executor = Workflow::Scheduled::ItilExecutor.new
      %w[problem change release].each do |module_name|
        workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[module_name])
        inputs = [[Workspace.current, workflow]]
        inputs.each do |input|
          expect(executor.send(:evaluate_on_list_count, *input)).to be >= 0
        end
        error_inputs = [[Workspace.current, nil], [nil, nil]]
        error_inputs.each do |input|
          expect { executor.send(:evaluate_on_list_count, *input) }.to raise_error(NoMethodError)
        end
      end
    end
  end
end

RSpec.describe Itil::AppCallbacksController, type: :controller, v2_controller: true do
  before { setup }
  %w[problem change release].each do |module_name|
    include_examples :ScheduledWorkflowCallback, { module_name: module_name }
  end
end
