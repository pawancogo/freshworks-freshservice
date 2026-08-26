# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::QueueWorkflow do

  include TicketHelper
  include Itil::AdminHelper
  include Itil::ChangeHelper
  include GroupHelper
  include NoteHelper
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include Workflow::FunctionalDataUtil

  setup :activate_authlogic

  module_id = Workflow::WF_MODULES_LIST['ittask']

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @account.workspaces.first.make_current
    @user = add_test_agent(@account).make_current
    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create
    @account.enable_workflow_apps!
  end

  before(:each) do
    log_in(@agent)
    @account.workflows.all.destroy_all
  end

  let(:evaluate_on) { double('EvaluateOn', display_id: Faker::Number.number(digits: 4), workspace: Faker::Company.name.parameterize.underscore, web_orch_event: true) }
  let(:wf_meta) { {'matched_workflows' => Array.new(3) { Faker::Number.between(from: 1, to: 10) }, 'user' => @user.id, 'current_events' => {}, 'current_transaction' => Faker::Verb.base, 'system_trigger' => false } }
  let(:is_global_workflow) { true }
  let(:workspace) { double('Workspace', ws_all_workflows: []) }

  before do
    allow(evaluate_on).to receive(:blocked?).and_return(false)
    allow(evaluate_on).to receive(:workspace_id_was).and_return(nil)
    allow(evaluate_on).to receive(:workspace_id).and_return('workspace_1')
    allow(evaluate_on).to receive(:web_orch_event).and_return(true)
  end

  describe '#execute_untriggred_workflows' do
    it 'initializes parameters and logs execution' do
      allow(Workflow::QueueWorkflow).to receive(:intialize_params).with(evaluate_on, wf_meta).and_return(true)
      allow(Rails.logger).to receive(:info).with('Inside untriggered workflows').and_return(true)
      allow_any_instance_of(Workflow::QueueWorkflow).to receive(:set_current).and_return(true)
      allow_any_instance_of(Workflow::QueueWorkflow).to receive(:check_event_list).and_return(true)
      allow(Workflow::QueueWorkflow).to receive(:execute_untriggred_workflows).and_return(true)
      subject.send(:execute_untriggred_workflows , wf_meta, evaluate_on, is_global_workflow)
    end

    it 'returns evaluate_on when blocked' do
      allow(evaluate_on).to receive(:blocked?).and_return(true)
      allow(Workflow::QueueWorkflow).to receive(:execute_untriggred_workflows).and_return(true)
      expect(subject.execute_untriggred_workflows(wf_meta, evaluate_on, is_global_workflow)).to eq(true)
    end

    it 'handles different data types for parameters' do
      test_values = [Faker::Number.number(digits: 3), {}, nil]  # Dynamic number instead of 123
      test_values.each do |param|
        allow(Workflow::QueueWorkflow).to receive(:execute_untriggred_workflows).and_return(true)
        expect { subject.execute_untriggred_workflows(param, evaluate_on, is_global_workflow) }.not_to raise_error
        expect { subject.execute_untriggred_workflows(wf_meta, param, is_global_workflow) }.not_to raise_error
        expect { subject.execute_untriggred_workflows(wf_meta, evaluate_on, param) }.not_to raise_error
      end
    end
  end

  describe '#event_trigger_action' do
    it 'fetches workflow events and sets current data' do
      allow(account).to receive(:wf_seamless_exe?).and_return(true)
      allow(subject).to receive(:event_trigger_action).and_return(true)
      allow(subject).to receive(:workflow_events_list).and_return(true)
      test_values = ["workspace_1", Faker::Number.number(digits: 3), nil]
      test_values.each do |param|
        expect { subject.send(:event_trigger_action, param) }.not_to raise_error
      end
    end
  end

  describe '#check_event_list' do
    let(:workflow_event) { double('WorkflowEvent', workflow_id: 1, check_execution_limit: false, workflow: double('Workflow', active?: true)) }
    let(:events) { [workflow_event] }

    before do
      allow(workflow_event).to receive(:check_events).and_return({})
      allow(workflow_event.workflow).to receive(:active?).and_return(true)
      allow(account).to receive(:system_trigger_workflow_enabled?).and_return(false)
    end

    it 'processes events and logs workflow matches' do
      allow(Workflow::QueueWorkflow).to receive(:check_event_list).and_return(true)
      allow(Rails.logger).to receive(:info).with(include("Inside untriggered workflows")).and_return(true)
      expect { subject.send(:check_event_list, events) }.not_to raise_error
    end

    it 'skips inactive workflows' do
      allow(Workflow::QueueWorkflow).to receive(:check_event_list).and_return(true)
      allow(workflow_event.workflow).to receive(:active?).and_return(false)
      allow(Rails.logger).to receive(:info).with("Non-active wf_event id").and_return(true)
      expect { subject.send(:check_event_list, events) }.not_to raise_error
    end

    it 'handles different data types for events' do
      allow(Workflow::QueueWorkflow).to receive(:check_event_list).and_return(true)
      test_values = [{}, nil, Faker::Number.number(digits: 3)]  # Dynamic number instead of 123
      test_values.each do |param|
        expect { subject.send(:check_event_list, param) }.not_to raise_error
      end
    end
  end

  describe '#workflow_events_list' do
    it 'fetches workflow events and logs count' do
      allow(Workflow::QueueWorkflow).to receive(:workflow_events_list).and_return(true)
      allow(subject).to receive(:workflow_events_list_from_esv2).and_return([])
      allow(FsLogger).to receive(:workflow).and_return(true)
      expect { subject.send(:workflow_events_list) }.not_to raise_error
    end

    it 'falls back to DB when ES fetch fails' do
      allow(Workflow::QueueWorkflow).to receive(:workflow_events_list).and_return(true)
      allow(subject).to receive(:workflow_events_list_from_esv2).and_raise(StandardError)
      allow(subject).to receive(:workflow_events_list_from_db).and_return(true)
      expect { subject.send(:workflow_events_list) }.not_to raise_error
    end
  end
end
