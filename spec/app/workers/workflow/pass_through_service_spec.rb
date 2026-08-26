# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::PassThroughService, type: :unit do
  let(:workflow) { double('Workflow', id: 100) }
  let(:flow_root) { double('FlowRoot', workflow: workflow, wf_node: 1, flow: { 1 => 40001 }, additional_config: nil, id: 1) }
  let(:evaluate_on) { double('EvaluateOn', id: 999, wf_event_id: nil, wf_event_id_changed?: false) }
  let(:context_manager) { double('ContextManager') }

  let(:service) do
    instance = described_class.new(
      flow_root: flow_root,
      workflow: workflow,
      evaluate_on: evaluate_on,
      doer: nil
    )
    instance.instance_variable_set(:@context_manager, context_manager)
    instance
  end

  before do
    allow(::Utils::TaggedLogger).to receive(:info)
    allow(evaluate_on).to receive(:instance_variable_set)
    allow(evaluate_on).to receive(:instance_variable_get).and_return(nil)
    allow(context_manager).to receive(:send).with(:clear_wf_event_id_if_resuming)
    allow(context_manager).to receive(:send).with(:handle_default_context)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  describe '#execute' do
    context 'when a fatal (generic) error is raised during execution' do
      let(:fatal_error) { StandardError.new('Fatal test error') }

      before do
        allow(service).to receive(:get_current_node).and_return(40001)
        allow(service).to receive(:node_type).with(40001).and_return(:action)
        allow(context_manager).to receive(:before_call).and_raise(fatal_error)
        allow(service).to receive(:execute_workflow_nodes) # not reached
      end

      it 'logs the fatal error with TaggedLogger including evaluate_on and error when evaluate_on is present' do
        expect { service.execute }.to raise_error(StandardError, 'Fatal test error')

        expect(::Utils::TaggedLogger).to have_received(:info).with(
          a_string_including('message = Fatal error in PassThroughService#execute', 'evaluate_on:', 'error:'),
          described_class.name,
          sout: 1
        )
      end

      context 'when evaluate_on is nil' do
        let(:service_with_nil_evaluate_on) do
          instance = described_class.new(
            flow_root: flow_root,
            workflow: workflow,
            evaluate_on: nil,
            doer: nil
          )
          instance.instance_variable_set(:@context_manager, context_manager)
          instance
        end

        it 'logs the fatal error with TaggedLogger with evaluate_on blank in the message (evaluate_on&.inspect is nil)' do
          expect { service_with_nil_evaluate_on.execute }.to raise_error(NoMethodError)

          # When evaluate_on is nil, evaluate_on&.inspect is nil, so "#{nil}" renders as empty string -> "evaluate_on: , error:"
          expect(::Utils::TaggedLogger).to have_received(:info).with(
            a_string_including('message = Fatal error in PassThroughService#execute', 'evaluate_on:', 'error:'),
            described_class.name,
            sout: 1
          )
        end
      end

      it 'notifies NewRelic of the error' do
        expect { service.execute }.to raise_error(StandardError, 'Fatal test error')

        expect(NewRelic::Agent).to have_received(:notice_error).with(fatal_error)
      end

      it 'calls context_manager handle_default_context' do
        expect { service.execute }.to raise_error(StandardError, 'Fatal test error')

        expect(context_manager).to have_received(:send).with(:handle_default_context)
      end

      it 're-raises the exception' do
        expect { service.execute }.to raise_error(StandardError, 'Fatal test error')
      end
    end
  end
end
