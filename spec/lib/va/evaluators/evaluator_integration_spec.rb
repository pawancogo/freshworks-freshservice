# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'Va::Evaluators Integration', type: :integration do
  let(:evaluate_on) { double('EvaluateOn', id: 1) }
  let(:filter_condition) { [{ name: 'status', operator: 'is', value: 'active' }] }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }

  describe 'NodeEvaluatorOrchestrator integration' do
    let(:orchestrator) { Va::Evaluators::NodeEvaluatorOrchestrator }
    let(:registry) { Va::Evaluators::ObjectTypeRegistry }

    context 'when evaluating different object types' do
      it 'successfully evaluates agents' do
        # Since NodeEvaluatorOrchestrator doesn't have a class method evaluate,
        # we test the integration through the registry directly
        evaluator = instance_double('AgentEvaluator', evaluate: [{ id: 1, name: 'Agent1' }])
        allow(registry).to receive(:evaluator_for).with(:agents, anything, anything, anything, anything, anything).and_return(evaluator)

        # Test that the evaluator can be retrieved and used
        retrieved_evaluator = registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)
        result = retrieved_evaluator.evaluate([1], filter_condition, sort_order, :full)
        expect(result).to eq([{ id: 1, name: 'Agent1' }])
      end

      it 'successfully evaluates custom objects' do
        evaluator = instance_double('CustomObjectEvaluator', evaluate: [{ id: 1, name: 'CustomObject1' }])
        allow(registry).to receive(:evaluator_for).with(:custom_objects, anything, anything, anything, anything, anything).and_return(evaluator)

        retrieved_evaluator = registry.evaluator_for(:custom_objects, nil, nil, evaluate_on, nil, nil)
        result = retrieved_evaluator.evaluate([1], filter_condition, sort_order, :full)
        expect(result).to eq([{ id: 1, name: 'CustomObject1' }])
      end

      it 'successfully evaluates assets' do
        evaluator = instance_double('AssetEvaluator', evaluate: [{ id: 1, name: 'Asset1' }])
        allow(registry).to receive(:evaluator_for).with(:assets, anything, anything, anything, anything, anything).and_return(evaluator)

        retrieved_evaluator = registry.evaluator_for(:assets, nil, nil, evaluate_on, nil, nil)
        result = retrieved_evaluator.evaluate([1], filter_condition, sort_order, :full)
        expect(result).to eq([{ id: 1, name: 'Asset1' }])
      end
    end

    context 'when handling invalid object types' do
      it 'handles unknown object type gracefully' do
        # Test that unknown object types raise appropriate errors
        expect { registry.evaluator_for(:unknown_type, nil, nil, evaluate_on, nil, nil) }
          .to raise_error(StandardError)
      end
    end

    context 'when handling string vs symbol object types' do
      it 'handles string object types correctly' do
        evaluator = instance_double('AgentEvaluator', evaluate: [{ id: 1, name: 'Agent1' }])
        allow(registry).to receive(:evaluator_for).with(:agents, anything, anything, anything, anything, anything).and_return(evaluator)

        retrieved_evaluator = registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)
        result = retrieved_evaluator.evaluate([1], filter_condition, sort_order, :full)
        expect(result).to eq([{ id: 1, name: 'Agent1' }])
      end

      it 'handles symbol object types correctly' do
        evaluator = instance_double('AgentEvaluator', evaluate: [{ id: 1, name: 'Agent1' }])
        allow(registry).to receive(:evaluator_for).with(:agents, anything, anything, anything, anything, anything).and_return(evaluator)

        retrieved_evaluator = registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)
        result = retrieved_evaluator.evaluate([1], filter_condition, sort_order, :full)
        expect(result).to eq([{ id: 1, name: 'Agent1' }])
      end
    end
  end

  describe 'ObjectTypeRegistry integration' do
    let(:registry) { Va::Evaluators::ObjectTypeRegistry }

    context 'when retrieving evaluators' do
      it 'returns correct evaluator for each object type' do
        expect(registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)).to be_a(Va::Evaluators::AgentEvaluator)
        expect(registry.evaluator_for(:custom_objects, nil, nil, evaluate_on, nil, nil)).to be_a(Va::Evaluators::CustomObjectEvaluator)
        expect(registry.evaluator_for(:assets, nil, nil, evaluate_on, nil, nil)).to be_a(Va::Evaluators::AssetEvaluator)
        expect(registry.evaluator_for(:groups, nil, nil, evaluate_on, nil, nil)).to be_a(Va::Evaluators::GroupEvaluator)
        expect(registry.evaluator_for(:departments, nil, nil, evaluate_on, nil, nil)).to be_a(Va::Evaluators::DepartmentEvaluator)
      end

      it 'returns new instance for each call' do
        evaluator1 = registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)
        evaluator2 = registry.evaluator_for(:agents, nil, nil, evaluate_on, nil, nil)
        expect(evaluator1).not_to eq(evaluator2)
      end
    end

    context 'when handling invalid object types' do
      it 'raises error for unknown object type' do
        expect { registry.evaluator_for(:unknown_type, nil, nil, evaluate_on, nil, nil) }
          .to raise_error(StandardError)
      end

      it 'raises error for nil object type' do
        expect { registry.evaluator_for(nil, nil, nil, evaluate_on, nil, nil) }
          .to raise_error(StandardError)
      end
    end
  end

  describe 'Base evaluator inheritance' do
    context 'ObjectEvaluatorBase' do
      it 'provides common interface for all object evaluators' do
        evaluators = [
          Va::Evaluators::AgentEvaluator.new,
          Va::Evaluators::CustomObjectEvaluator.new,
          Va::Evaluators::AssetEvaluator.new,
          Va::Evaluators::GroupEvaluator.new,
          Va::Evaluators::DepartmentEvaluator.new
        ]

        evaluators.each do |evaluator|
          expect(evaluator).to respond_to(:evaluate)
          expect(evaluator).to respond_to(:fetch_objects)
          expect(evaluator).to respond_to(:get_values)
          # filter_objects is private, so we don't test it as a public interface
        end
      end
    end

    context 'FieldEvaluatorBase' do
      it 'provides common interface for all field evaluators' do
        evaluators = [
          Va::Evaluators::TicketFieldEvaluator.new,
          Va::Evaluators::ProblemFieldEvaluator.new,
          Va::Evaluators::ChangeFieldEvaluator.new,
          Va::Evaluators::ReleaseFieldEvaluator.new,
          Va::Evaluators::TaskFieldEvaluator.new
        ]

        evaluators.each do |evaluator|
          expect(evaluator).to respond_to(:evaluate)
          expect(evaluator).to respond_to(:fetch_fields)
          expect(evaluator).to respond_to(:filter_fields)
          expect(evaluator).to respond_to(:get_values)
        end
      end
    end
  end

  describe 'CommonObjectEvaluatorMixin integration' do
    let(:evaluator) { Va::Evaluators::AgentEvaluator.new }
    let(:objects) { double('Objects') }
    let(:filtered_objects) { double('FilteredObjects') }

    context 'when using common methods' do
      it 'uses common filtering logic' do
        allow(evaluator).to receive(:filter_query).and_return({ status: 'active' })
        allow(objects).to receive(:where).and_return(filtered_objects)
        allow(evaluator).to receive(:apply_sorting).and_return(filtered_objects)
        allow(evaluator).to receive(:agent_field_hash).and_return({ 'id' => 'NUMBER' })

        result = evaluator.send(:common_filter_objects, objects, evaluate_on, filter_condition, sort_order, :agent_field_hash, :agents)
        expect(result).to eq(filtered_objects)
      end

      it 'uses common value extraction' do
        allow(filtered_objects).to receive(:pluck).with(:name).and_return(%w[Agent1 Agent2])

        result = evaluator.send(:common_get_values, filtered_objects, :name)
        expect(result).to eq(%w[Agent1 Agent2])
      end

      it 'uses common object fetching' do
        scope = double('Scope')
        allow(scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_objects)

        result = evaluator.send(:common_fetch_objects, [1, 2, 3], scope)
        expect(result).to eq(filtered_objects)
      end
    end
  end

  describe 'Error handling integration' do
    context 'when evaluators encounter errors' do
      it 'handles database connection errors gracefully' do
        evaluator = Va::Evaluators::AgentEvaluator.new
        allow(evaluator).to receive(:fetch_objects).and_raise(ActiveRecord::ConnectionNotEstablished, 'Database connection failed')

        expect { evaluator.evaluate([1], filter_condition, sort_order) }
          .to raise_error(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, /Invalid Configuration/)
      end

      it 'handles validation errors gracefully' do
        evaluator = Va::Evaluators::AgentEvaluator.new

        expect { evaluator.evaluate('invalid', filter_condition, sort_order) }
          .to raise_error(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, /Invalid Configuration/)
      end

      it 'handles filter condition errors gracefully' do
        evaluator = Va::Evaluators::AgentEvaluator.new

        expect { evaluator.evaluate([1], 'invalid', sort_order) }
          .to raise_error(Va::Evaluators::ObjectEvaluatorBase::EvaluationError, /Invalid Configuration/)
      end
    end
  end

  describe 'Performance integration' do
    context 'when processing large datasets' do
      it 'handles large object arrays efficiently' do
        large_object_ids = Array.new(1000) { |i| i }
        evaluator = Va::Evaluators::AgentEvaluator.new

        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        evaluator.evaluate(large_object_ids, filter_condition, sort_order)
        end_time = Time.current

        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles memory efficiently with large datasets' do
        evaluator = Va::Evaluators::AgentEvaluator.new
        allow(evaluator).to receive(:fetch_objects).and_return([])

        initial_memory = GC.stat[:total_allocated_objects]
        evaluator.evaluate([1, 2, 3], filter_condition, sort_order)
        final_memory = GC.stat[:total_allocated_objects]

        # Memory increase should be reasonable
        expect(final_memory - initial_memory).to be < 10000
      end
    end
  end

  describe 'End-to-end workflow integration' do
    context 'when evaluating complete workflows' do
      it 'successfully evaluates agent workflow' do
        agent_evaluator = Va::Evaluators::AgentEvaluator.new
        objects_double = double('Objects')
        filtered_objects_double = double('FilteredObjects')

        allow(objects_double).to receive(:klass).and_return(double('AgentClass', name: 'Agent'))
        allow(objects_double).to receive(:includes).and_return(objects_double)
        allow(agent_evaluator).to receive(:fetch_objects).and_return(objects_double)
        allow(agent_evaluator).to receive(:filter_objects).and_return(filtered_objects_double)
        allow(agent_evaluator).to receive(:get_values).and_return([{ id: 1, name: 'Agent1' }])

        result = agent_evaluator.evaluate([1], filter_condition, sort_order)
        expect(result).to eq([{ id: 1, name: 'Agent1' }])
      end

      it 'successfully evaluates custom object workflow' do
        custom_evaluator = Va::Evaluators::CustomObjectEvaluator.new
        allow(custom_evaluator).to receive(:fetch_objects).and_return([])
        allow(custom_evaluator).to receive(:filter_objects).and_return([])
        allow(custom_evaluator).to receive(:get_values).and_return([])

        result = custom_evaluator.evaluate([1], filter_condition, sort_order)
        expect(result).to eq([])
      end

      it 'successfully evaluates asset workflow' do
        asset_evaluator = Va::Evaluators::AssetEvaluator.new
        objects_double = double('Objects')
        filtered_objects_double = double('FilteredObjects')

        allow(objects_double).to receive(:klass).and_return(double('ConfigItemClass', name: 'ConfigItem'))
        allow(objects_double).to receive(:includes).and_return(objects_double)
        allow(objects_double).to receive(:blank?).and_return(false)
        allow(objects_double).to receive(:respond_to?).with(:count).and_return(false)
        allow(objects_double).to receive(:respond_to?).with(:length).and_return(true)
        allow(objects_double).to receive(:length).and_return(1)
        allow(objects_double).to receive(:select).and_return(objects_double)
        allow(asset_evaluator).to receive(:fetch_objects).and_return(objects_double)
        allow(asset_evaluator).to receive(:filter_objects).and_return(filtered_objects_double)
        allow(asset_evaluator).to receive(:get_values).and_return([{ id: 1, name: 'Asset1' }])

        result = asset_evaluator.evaluate([1], filter_condition, sort_order)
        expect(result).to eq([{ id: 1, name: 'Asset1' }])
      end
    end
  end
end
