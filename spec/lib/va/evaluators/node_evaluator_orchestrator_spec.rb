# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::NodeEvaluatorOrchestrator, type: :unit do
  let(:flow_root) { double('FlowRoot') }
  let(:workflow) { double('Workflow') }
  let(:evaluate_on) { double('EvaluateOn', id: 1) }
  let(:doer) { double('Doer') }
  let(:execution_job_id) { 'job_123' }
  let(:evaluate_type) { :users }
  let(:filter_condition) { { name: 'status', operator: 'is', value: 'open' } }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }
  let(:object_ids) { [1, 2, 3] }
  let(:evaluator) { double('Evaluator') }
  let(:orchestrator) { described_class.new(flow_root, workflow, evaluate_on, doer, execution_job_id) }

  before do
    # Mock the DataProjectionStrategy module constants properly
    stub_const('Va::Evaluators::DataProjectionStrategy::PROJECTION_STRATEGIES', {
      minimal: { attributes: [:id, :name], associations: [], custom_fields: false },
      extended: { attributes: [:id, :name, :description], associations: [], custom_fields: true },
      full: { attributes: :all, associations: :all, custom_fields: true }
    })

    stub_const('Va::Evaluators::DataProjectionStrategy::CUSTOM_PROJECTIONS', {
      asset_summary: { attributes: [:id, :name, :asset_tag], associations: [], custom_fields: false },
      agent_basic: { attributes: [:id, :name, :email], associations: [], custom_fields: false }
    })

    allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_return(evaluator)
    allow(evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'User1' }])
  end

  describe '#evaluate' do
    context 'when all parameters are valid' do
      it 'calls ObjectTypeRegistry.evaluator_for with correct parameters' do
        expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:users, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
        orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      end

      it 'calls evaluator.evaluate with correct parameters' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :full)
        orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      end

      it 'returns the result from evaluator.evaluate' do
        result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
        expect(result).to eq([{ id: 1, name: 'User1' }])
      end

      it 'handles string evaluate_type' do
        expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:users, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
        orchestrator.evaluate('users', filter_condition, sort_order, object_ids)
      end

      it 'handles symbol evaluate_type' do
        expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:agents, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
        orchestrator.evaluate(:agents, filter_condition, sort_order, object_ids)
      end
    end

    context 'when projection_strategy is provided' do
      it 'calls evaluator.evaluate with minimal projection strategy' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :minimal)
        orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, :minimal)
      end

      it 'calls evaluator.evaluate with extended projection strategy' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :extended)
        orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, :extended)
      end

      it 'calls evaluator.evaluate with full projection strategy (default)' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :full)
        orchestrator.evaluate( evaluate_type, filter_condition, sort_order, object_ids, :full)
      end

      it 'calls evaluator.evaluate with custom projection strategy' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :asset_summary)
        orchestrator.evaluate( evaluate_type, filter_condition, sort_order, object_ids, :asset_summary)
      end

      it 'handles string projection strategy' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :minimal)
        orchestrator.evaluate( evaluate_type, filter_condition, sort_order, object_ids, 'minimal')
      end
    end

    context 'when object_ids is not provided' do
      it 'calls evaluator.evaluate with nil object_ids' do
        expect(evaluator).to receive(:evaluate).with(nil, filter_condition, sort_order, :full)
        orchestrator.evaluate( evaluate_type, filter_condition, sort_order)
      end
    end

    context 'when filter_condition is empty' do
      it 'calls evaluator.evaluate with empty filter_condition' do
        expect(evaluator).to receive(:evaluate).with(object_ids, {}, sort_order, :full)
        orchestrator.evaluate( evaluate_type, {}, sort_order, object_ids)
      end
    end

    context 'when sort_order is empty' do
      it 'calls evaluator.evaluate with empty sort_order' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, {}, :full)
        orchestrator.evaluate( evaluate_type, filter_condition, {}, object_ids)
      end
    end

    context 'when evaluator returns empty array' do
      before do
        allow(evaluator).to receive(:evaluate).and_return([])
      end

      it 'returns empty array' do
        result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
        expect(result).to eq([])
      end
    end

    context 'when evaluator returns multiple results' do
      before do
        allow(evaluator).to receive(:evaluate).and_return([
          { id: 1, name: 'User1' },
          { id: 2, name: 'User2' },
          { id: 3, name: 'User3' }
        ])
      end

      it 'returns all results' do
        result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
        expect(result).to eq([
          { id: 1, name: 'User1' },
          { id: 2, name: 'User2' },
          { id: 3, name: 'User3' }
        ])
      end
    end
  end

  describe '#available_projection_strategies' do
    before do
      # Mock the DataProjectionStrategy module
      stub_const('Va::Evaluators::DataProjectionStrategy', Module.new)
      allow(Va::Evaluators::DataProjectionStrategy).to receive(:PROJECTION_STRATEGIES).and_return({
        minimal: { assets: [:id, :name] },
        extended: { assets: [:id, :name, :description] },
        full: :all_fields
      })
      allow(Va::Evaluators::DataProjectionStrategy).to receive(:CUSTOM_PROJECTIONS).and_return({
        asset_summary: { assets: [:id, :name, :asset_tag] },
        agent_basic: { agents: [:id, :name, :email] }
      })
    end

    it 'returns merged projection strategies' do
      result = orchestrator.send(:available_projection_strategies)
      expect(result).to include(:minimal, :extended, :full, :asset_summary, :agent_basic)
    end

    it 'includes standard projection strategies' do
      result = orchestrator.send(:available_projection_strategies)
      expect(result[:minimal]).to eq({ attributes: [:id, :name], associations: [], custom_fields: false })
      expect(result[:extended]).to eq({ attributes: [:id, :name, :description], associations: [], custom_fields: true })
      expect(result[:full]).to eq({ attributes: :all, associations: :all, custom_fields: true })
    end

    it 'includes custom projection strategies' do
      result = orchestrator.send(:available_projection_strategies)
      expect(result[:asset_summary]).to eq({ attributes: [:id, :name, :asset_tag], associations: [], custom_fields: false })
      expect(result[:agent_basic]).to eq({ attributes: [:id, :name, :email], associations: [], custom_fields: false })
    end
  end

  describe '#valid_projection_strategy?' do
    before do
      # Mock the DataProjectionStrategy module
      stub_const('Va::Evaluators::DataProjectionStrategy', Module.new)
      allow(Va::Evaluators::DataProjectionStrategy).to receive(:PROJECTION_STRATEGIES).and_return({
        minimal: { assets: [:id, :name] },
        extended: { assets: [:id, :name, :description] },
        full: :all_fields
      })
      allow(Va::Evaluators::DataProjectionStrategy).to receive(:CUSTOM_PROJECTIONS).and_return({
        asset_summary: { assets: [:id, :name, :asset_tag] },
        agent_basic: { agents: [:id, :name, :email] }
      })
    end

    context 'when strategy exists in standard strategies' do
      it 'returns true for minimal strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :minimal)).to be true
      end

      it 'returns true for extended strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :extended)).to be true
      end

      it 'returns true for full strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :full)).to be true
      end

      it 'returns true for string strategy name' do
        expect(orchestrator.send(:valid_projection_strategy?, 'minimal')).to be true
      end
    end

    context 'when strategy exists in custom strategies' do
      it 'returns true for asset_summary strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :asset_summary)).to be true
      end

      it 'returns true for agent_basic strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :agent_basic)).to be true
      end

      it 'returns true for string custom strategy name' do
        expect(orchestrator.send(:valid_projection_strategy?, 'asset_summary')).to be true
      end
    end

    context 'when strategy does not exist' do
      it 'returns false for invalid strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, :invalid_strategy)).to be false
      end

      it 'returns false for nil strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, nil)).to be false
      end

      it 'returns false for empty string strategy' do
        expect(orchestrator.send(:valid_projection_strategy?, '')).to be false
      end
    end
  end

  describe 'integration with ObjectTypeRegistry' do
    it 'uses ObjectTypeRegistry to get the correct evaluator' do
      expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:agents, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
      orchestrator.evaluate(:agents, filter_condition, sort_order, object_ids)
    end

    it 'handles different evaluate_types correctly' do
      # Test with a few known evaluator types
      [:agents, :groups, :departments].each do |object_type|
        evaluator_double = double('Evaluator')
        allow(evaluator_double).to receive(:evaluate).and_return([])
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(object_type).and_return(evaluator_double)

        expect { orchestrator.evaluate(object_type, filter_condition, sort_order, object_ids) }.not_to raise_error
      end
    end
  end

  describe 'error handling' do
    context 'when ObjectTypeRegistry raises an error' do
      it 'handles the error gracefully and re-raises the exception' do
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_raise(RuntimeError, 'No evaluator found')

        expect { orchestrator.evaluate(:invalid_type, filter_condition, sort_order, object_ids) }.to raise_error(RuntimeError, 'No evaluator found')
      end
    end

    context 'when evaluator.evaluate raises an error' do
      it 'handles the error gracefully and re-raises the exception' do
        allow(evaluator).to receive(:evaluate).and_raise(StandardError, 'Evaluation failed')

        expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }.to raise_error(StandardError, 'Evaluation failed')
      end
    end
  end

  describe 'performance characteristics' do
    it 'evaluates efficiently for single requests' do
      start_time = Time.current
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      end_time = Time.current

      expect(end_time - start_time).to be < 0.1 # Should complete quickly
    end

    it 'handles multiple evaluations efficiently' do
      start_time = Time.current
      100.times { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
      end_time = Time.current

      expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
    end

    it 'handles memory efficiently with multiple evaluations' do
      initial_memory = GC.stat[:total_allocated_objects]
      100.times { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
      final_memory = GC.stat[:total_allocated_objects]

      # Memory increase should be reasonable (adjusted for normal variance)
      expect(final_memory - initial_memory).to be < 15000
    end
  end

  describe 'projection strategy performance' do
    before do
      allow(evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'User1' }])
    end

    it 'performs efficiently with minimal projection' do
      start_time = Time.current
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, :minimal)
      end_time = Time.current

      expect(end_time - start_time).to be < 0.1
    end

    it 'performs efficiently with extended projection' do
      start_time = Time.current
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, :extended)
      end_time = Time.current

      expect(end_time - start_time).to be < 0.1
    end

    it 'performs efficiently with full projection' do
      start_time = Time.current
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, :full)
      end_time = Time.current

      expect(end_time - start_time).to be < 0.1
    end
  end

  describe 'end-to-end scenarios' do
    it 'successfully orchestrates a complete evaluation workflow' do
      result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      expect(result).to eq([{ id: 1, name: 'User1' }])
    end

    it 'handles different evaluate types correctly' do
      # Test with different evaluator types
      [:agents, :groups, :departments, :locations].each do |evaluate_type|
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(evaluate_type).and_return(evaluator)

        result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
        expect(result).to eq([{ id: 1, name: 'User1' }])
      end
    end

    it 'gracefully handles evaluation errors and re-raises the exception' do
      allow(evaluator).to receive(:evaluate).and_raise(StandardError, 'Database connection failed')

      expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }.to raise_error(StandardError, 'Database connection failed')
    end

    it 'handles edge cases gracefully' do
      # Test with nil object_ids
      expect(evaluator).to receive(:evaluate).with(nil, filter_condition, sort_order, :full)
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, nil)

      # Test with empty filter_condition
      expect(evaluator).to receive(:evaluate).with(object_ids, {}, sort_order, :full)
      orchestrator.evaluate(evaluate_type, {}, sort_order, object_ids)

      # Test with empty sort_order
      expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, {}, :full)
      orchestrator.evaluate(evaluate_type, filter_condition, {}, object_ids)
    end
  end

  describe 'integration with workflow system' do
    it 'can be used as part of a larger workflow system' do
      # Simulate a workflow scenario
      workflow_data = {
        evaluate_on: evaluate_on,
        evaluate_type: evaluate_type,
        filter_condition: filter_condition,
        sort_order: sort_order,
        object_ids: object_ids
      }

      result = orchestrator.evaluate(
        workflow_data[:evaluate_type],
        workflow_data[:filter_condition],
        workflow_data[:sort_order],
        workflow_data[:object_ids]
      )

      expect(result).to eq([{ id: 1, name: 'User1' }])
    end

    it 'maintains consistency across multiple calls' do
      result1 = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      result2 = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)

      expect(result1).to eq(result2)
    end
  end

  describe 'method signature' do
    it 'has the expected method signature' do
      method = orchestrator.method(:evaluate)
      expect(method.parameters).to eq([
        [:req, :evaluate_type],
        [:req, :filter_condition],
        [:req, :sort_order],
        [:opt, :object_ids],
        [:opt, :projection_strategy]
      ])
    end

    it 'is an instance method' do
      expect(orchestrator).to respond_to(:evaluate)
      expect(described_class).not_to respond_to(:evaluate)
    end
  end

  describe 'documentation and usage' do
    it 'follows the documented usage pattern' do
      # This test ensures the method works as documented
      result = orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
      expect(result).to be_an(Array)
    end

    it 'can handle various data types for evaluate_type' do
      # Test with string
      orchestrator.evaluate('users', filter_condition, sort_order, object_ids)

      # Test with symbol
      orchestrator.evaluate(:users, filter_condition, sort_order, object_ids)
    end
  end

  # Additional test cases for node evaluator orchestrator coverage
  describe 'NodeEvaluatorOrchestrator coverage' do
    it 'returns empty array when evaluate_on is blank' do
      result = orchestrator.evaluate(nil, evaluate_type, filter_condition, sort_order, object_ids)
      expect(result).to eq([])
    end

    it 'returns empty array when evaluate_type is blank' do
      result = orchestrator.evaluate(nil, filter_condition, sort_order, object_ids)
      expect(result).to eq([])
    end

    it 'converts string evaluate_type to symbol' do
      expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:agent, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
      orchestrator.evaluate('agent', filter_condition, sort_order, object_ids)
    end

    it 'handles exceptions gracefully and re-raises the exception' do
      allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_raise(StandardError.new('Test error'))

      expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }.to raise_error(StandardError, 'Test error')
    end
  end

  describe 'projection strategy integration' do
    context 'with different evaluator types' do
      let(:asset_evaluator) { double('AssetEvaluator') }
      let(:agent_evaluator) { double('AgentEvaluator') }
      let(:requester_evaluator) { double('RequesterEvaluator') }
      let(:service_item_evaluator) { double('ServiceItemEvaluator') }

      before do
        allow(asset_evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'Asset1' }])
        allow(agent_evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'Agent1' }])
        allow(requester_evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'Requester1' }])
        allow(service_item_evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'ServiceItem1' }])
      end

      it 'works with asset evaluator and different projection strategies' do
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:assets, flow_root, workflow, evaluate_on, doer, execution_job_id, nil).and_return(asset_evaluator)

        [:minimal, :asset_summary, :standard, :full].each do |strategy|
          expect(asset_evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, strategy)
          orchestrator.evaluate( :assets, filter_condition, sort_order, object_ids, strategy)
        end
      end

      it 'works with agent evaluator and different projection strategies' do
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:agents, flow_root, workflow, evaluate_on, doer, execution_job_id, nil).and_return(agent_evaluator)

        [:minimal, :agent_basic, :standard, :agent_full].each do |strategy|
          expect(agent_evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, strategy)
          orchestrator.evaluate( :agents, filter_condition, sort_order, object_ids, strategy)
        end
      end

      it 'works with requester evaluator and different projection strategies' do
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:requesters, flow_root, workflow, evaluate_on, doer, execution_job_id, nil).and_return(requester_evaluator)

        [:minimal, :requester_basic, :requester_summary, :requester_detailed].each do |strategy|
          expect(requester_evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, strategy)
          orchestrator.evaluate( :requesters, filter_condition, sort_order, object_ids, strategy)
        end
      end

      it 'works with service item evaluator and different projection strategies' do
        allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:service_items, flow_root, workflow, evaluate_on, doer, execution_job_id, nil).and_return(service_item_evaluator)

        [:minimal, :service_item_basic, :service_item_summary, :service_item_detailed].each do |strategy|
          expect(service_item_evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, strategy)
          orchestrator.evaluate( :service_items, filter_condition, sort_order, object_ids, strategy)
        end
      end
    end
  end

  describe 'backward compatibility' do
    it 'maintains backward compatibility with existing code' do
      # Test that existing code without projection_strategy parameter still works
      expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :full)
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
    end

    it 'defaults to full projection strategy when not specified' do
      expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :full)
      orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
    end
  end

  # Additional tests for uncovered lines
  describe 'uncovered line coverage' do
    describe 'error handling in evaluate method' do
      context 'when ObjectEvaluatorBase::EvaluationError is raised' do
        before do
          allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_return(evaluator)
          allow(evaluator).to receive(:evaluate).and_raise(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, 'Object mismatch error')
          allow(Rails.logger).to receive(:error)
          allow(NewRelic::Agent).to receive(:notice_error)
        end

        it 'handles ObjectEvaluatorBase::EvaluationError and logs context' do
          expect(Rails.logger).to receive(:error).with('Object mismatch error in NodeEvaluatorOrchestrator: Object mismatch error')
          expect(NewRelic::Agent).to receive(:notice_error).with(
            kind_of(Va::Evaluators::ObjectEvaluatorBase::EvaluationError),
            hash_including(
              context: hash_including(
                evaluate_type: evaluate_type,
                object_ids: object_ids&.size,
                projection_strategy: :full
              )
            )
          )

          expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
            .to raise_error(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, 'Object mismatch error')
        end

        it 'handles ObjectEvaluatorBase::EvaluationError with nil object_ids and logs context' do
          expect(Rails.logger).to receive(:error).with('Object mismatch error in NodeEvaluatorOrchestrator: Object mismatch error')
          expect(NewRelic::Agent).to receive(:notice_error).with(
            kind_of(Va::Evaluators::ObjectEvaluatorBase::EvaluationError),
            hash_including(
              context: hash_including(
                evaluate_type: evaluate_type,
                object_ids: nil&.size,  # This covers line 209 when object_ids is nil
                projection_strategy: :full
              )
            )
          )

          expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, nil) }
            .to raise_error(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, 'Object mismatch error')
        end
      end

      context 'when ArgumentError is raised' do
        before do
          allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_return(evaluator)
          allow(evaluator).to receive(:evaluate).and_raise(ArgumentError, 'Invalid argument')
          allow(Rails.logger).to receive(:error)
          allow(NewRelic::Agent).to receive(:notice_error)
        end

        it 'handles ArgumentError and logs error' do
          expect(Rails.logger).to receive(:error).with('Input validation error: Invalid argument')
          expect(NewRelic::Agent).to receive(:notice_error).with(kind_of(ArgumentError))

          expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
            .to raise_error(ArgumentError, 'Invalid argument')
        end
      end

      context 'when TypeError is raised' do
        before do
          allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_return(evaluator)
          allow(evaluator).to receive(:evaluate).and_raise(TypeError, 'Type error')
          allow(Rails.logger).to receive(:error)
          allow(NewRelic::Agent).to receive(:notice_error)
        end

        it 'handles TypeError and logs error' do
          expect(Rails.logger).to receive(:error).with('Input validation error: Type error')
          expect(NewRelic::Agent).to receive(:notice_error).with(kind_of(TypeError))

          expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
            .to raise_error(TypeError, 'Type error')
        end
      end

      context 'when StandardError is raised' do
        before do
          allow(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).and_return(evaluator)
          allow(evaluator).to receive(:evaluate).and_raise(StandardError, 'General error')
          allow(Rails.logger).to receive(:error)
          allow(NewRelic::Agent).to receive(:notice_error)
        end

        it 'handles StandardError and logs context' do
          expect(Rails.logger).to receive(:error).with('Evaluation failed in NodeEvaluatorOrchestrator: General error')
          expect(NewRelic::Agent).to receive(:notice_error).with(
            kind_of(StandardError),
            hash_including(
              context: hash_including(
                evaluate_type: evaluate_type,
                error_class: 'StandardError'
              )
            )
          )

          expect { orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids) }
            .to raise_error(StandardError, 'General error')
        end
      end
    end

    describe 'validate_evaluate_on! method' do
      it 'raises error when evaluate_on is nil' do
        orchestrator_with_nil_evaluate_on = described_class.new(flow_root, workflow, nil, doer, execution_job_id)
        allow(Rails.logger).to receive(:info)

        expect { orchestrator_with_nil_evaluate_on.send(:validate_evaluate_on!) }
          .to raise_error(StandardError, 'evaluate_on cannot be nil or empty')
      end

      it 'raises error when evaluate_on is empty' do
        orchestrator_with_empty_evaluate_on = described_class.new(flow_root, workflow, '', doer, execution_job_id)
        allow(Rails.logger).to receive(:info)

        expect { orchestrator_with_empty_evaluate_on.send(:validate_evaluate_on!) }
          .to raise_error(StandardError, 'evaluate_on cannot be nil or empty')
      end

      it 'does not raise error when evaluate_on is present' do
        allow(Rails.logger).to receive(:info)
        expect { orchestrator.send(:validate_evaluate_on!) }.not_to raise_error
      end
    end

    describe 'evaluate method with blank parameters' do
      it 'returns empty array when evaluate_on is blank' do
        orchestrator_with_blank_evaluate_on = described_class.new(flow_root, workflow, nil, doer, execution_job_id)
        result = orchestrator_with_blank_evaluate_on.evaluate(evaluate_type, filter_condition, sort_order, object_ids)
        expect(result).to eq([])
      end

      it 'returns empty array when evaluate_type is blank' do
        result = orchestrator.evaluate(nil, filter_condition, sort_order, object_ids)
        expect(result).to eq([])
      end

      it 'converts string evaluate_type to symbol' do
        expect(Va::Evaluators::ObjectTypeRegistry).to receive(:evaluator_for).with(:agent, flow_root, workflow, evaluate_on, doer, execution_job_id, nil)
        orchestrator.evaluate('agent', filter_condition, sort_order, object_ids)
      end

      it 'converts string projection_strategy to symbol' do
        expect(evaluator).to receive(:evaluate).with(object_ids, filter_condition, sort_order, :minimal)
        orchestrator.evaluate(evaluate_type, filter_condition, sort_order, object_ids, 'minimal')
      end
    end
  end
end
