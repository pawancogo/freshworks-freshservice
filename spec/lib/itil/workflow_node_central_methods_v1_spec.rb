# frozen_string_literal: true

require 'spec_helper'

describe Itil::WorkflowNodeCentralMethods, type: :unit do
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:test_class) do
    Class.new do
      include Itil::WorkflowNodeCentralMethods

      attr_accessor :workflow

      def initialize(workflow)
        @workflow = workflow
      end
    end
  end

  let(:workflow) { create_workflow(account_id: Account.current.id, module_id: 1) }
  let(:subject_instance) { test_class.new(workflow) }

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  describe '#search_prev_node_in_all_events' do
    let(:adj_node_id) { 40001 }

    context 'when er_subflows feature is enabled' do
      let(:composite_workflow) { double('CompositeWorkflow') }

      before do
        allow(Account.current).to receive(:er_subflows?).and_return(true)
        allow(Workflow::ModuleFactory).to receive(:get_composite_workflow).with(workflow).and_return(composite_workflow)
      end

      context 'when composite_workflow has blocks with matching flow' do
        let(:block1) { double('Block', flow: { 1 => 20001, 20001 => adj_node_id }) }
        let(:block2) { double('Block', flow: { 2 => 30001 }) }

        before do
          allow(composite_workflow).to receive(:blocks).and_return([block1, block2])
        end

        it 'calls set_composite_workflow and returns the key from matching block flow' do
          result = subject_instance.search_prev_node_in_all_events(adj_node_id)
          expect(result).to eq(20001)
        end

        it 'should get composite workflow only if it is not available' do
          subject_instance.instance_variable_set(:@composite_workflow, composite_workflow)
          result = subject_instance.search_prev_node_in_all_events(adj_node_id)
          expect(result).to eq(20001)
        end
      end
    end
  end
end
