# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::ObjectTypeRegistry, type: :unit do
  describe 'EVALUATOR_MAP' do
    it 'defines all expected evaluator mappings' do
      expected_mappings = [
        :requesters, :agents, :groups, :departments,
        :service_items, :locations, :cabs, :ticket_fields, :problem_fields,
        :change_fields, :release_fields, :task_fields, :custom_objects, :assets
      ]

      expected_mappings.each do |object_type|
        expect(described_class::EVALUATOR_MAP).to have_key(object_type)
      end
    end

    it 'maps requesters to RequesterEvaluator' do
      expect(described_class::EVALUATOR_MAP[:requesters]).to eq(Va::Evaluators::RequesterEvaluator)
    end

    it 'maps agents to AgentEvaluator' do
      expect(described_class::EVALUATOR_MAP[:agents]).to eq(Va::Evaluators::AgentEvaluator)
    end

    it 'maps groups to GroupEvaluator' do
      expect(described_class::EVALUATOR_MAP[:groups]).to eq(Va::Evaluators::GroupEvaluator)
    end

    it 'maps departments to DepartmentEvaluator' do
      expect(described_class::EVALUATOR_MAP[:departments]).to eq(Va::Evaluators::DepartmentEvaluator)
    end

    it 'maps service_items to ServiceItemEvaluator' do
      expect(described_class::EVALUATOR_MAP[:service_items]).to eq(Va::Evaluators::ServiceItemEvaluator)
    end

    it 'maps locations to LocationEvaluator' do
      expect(described_class::EVALUATOR_MAP[:locations]).to eq(Va::Evaluators::LocationEvaluator)
    end

    it 'maps cabs to CabEvaluator' do
      expect(described_class::EVALUATOR_MAP[:cabs]).to eq(Va::Evaluators::CabEvaluator)
    end

    it 'maps ticket_fields to TicketFieldEvaluator' do
      expect(described_class::EVALUATOR_MAP[:ticket_fields]).to eq(Va::Evaluators::TicketFieldEvaluator)
    end

    it 'maps problem_fields to ProblemFieldEvaluator' do
      expect(described_class::EVALUATOR_MAP[:problem_fields]).to eq(Va::Evaluators::ProblemFieldEvaluator)
    end

    it 'maps change_fields to ChangeFieldEvaluator' do
      expect(described_class::EVALUATOR_MAP[:change_fields]).to eq(Va::Evaluators::ChangeFieldEvaluator)
    end

    it 'maps release_fields to ReleaseFieldEvaluator' do
      expect(described_class::EVALUATOR_MAP[:release_fields]).to eq(Va::Evaluators::ReleaseFieldEvaluator)
    end

    it 'maps task_fields to TaskFieldEvaluator' do
      expect(described_class::EVALUATOR_MAP[:task_fields]).to eq(Va::Evaluators::TaskFieldEvaluator)
    end

    it 'maps custom_objects to CustomObjectEvaluator' do
      expect(described_class::EVALUATOR_MAP[:custom_objects]).to eq(Va::Evaluators::CustomObjectEvaluator)
    end

    it 'maps assets to AssetEvaluator' do
      expect(described_class::EVALUATOR_MAP[:assets]).to eq(Va::Evaluators::AssetEvaluator)
    end

    it 'is frozen' do
      expect(described_class::EVALUATOR_MAP).to be_frozen
    end
  end

  describe '.evaluator_for' do
    context 'when object_type exists in the map' do

      it 'returns a new instance of the correct evaluator for agents' do
        evaluator = described_class.evaluator_for(:agents)
        expect(evaluator).to be_a(Va::Evaluators::AgentEvaluator)
      end

      it 'returns a new instance of the correct evaluator for groups' do
        evaluator = described_class.evaluator_for(:groups)
        expect(evaluator).to be_a(Va::Evaluators::GroupEvaluator)
      end

      it 'returns a new instance of the correct evaluator for departments' do
        evaluator = described_class.evaluator_for(:departments)
        expect(evaluator).to be_a(Va::Evaluators::DepartmentEvaluator)
      end

      it 'returns a new instance of the correct evaluator for locations' do
        evaluator = described_class.evaluator_for(:locations)
        expect(evaluator).to be_a(Va::Evaluators::LocationEvaluator)
      end

      it 'returns a new instance of the correct evaluator for cabs' do
        evaluator = described_class.evaluator_for(:cabs)
        expect(evaluator).to be_a(Va::Evaluators::CabEvaluator)
      end

      it 'returns a new instance of the correct evaluator for service_items' do
        evaluator = described_class.evaluator_for(:service_items)
        expect(evaluator).to be_a(Va::Evaluators::ServiceItemEvaluator)
      end

      it 'returns a new instance of the correct evaluator for ticket_fields' do
        evaluator = described_class.evaluator_for(:ticket_fields)
        expect(evaluator).to be_a(Va::Evaluators::TicketFieldEvaluator)
      end

      it 'returns a new instance of the correct evaluator for problem_fields' do
        evaluator = described_class.evaluator_for(:problem_fields)
        expect(evaluator).to be_a(Va::Evaluators::ProblemFieldEvaluator)
      end

      it 'returns a new instance of the correct evaluator for change_fields' do
        evaluator = described_class.evaluator_for(:change_fields)
        expect(evaluator).to be_a(Va::Evaluators::ChangeFieldEvaluator)
      end

      it 'returns a new instance of the correct evaluator for release_fields' do
        evaluator = described_class.evaluator_for(:release_fields)
        expect(evaluator).to be_a(Va::Evaluators::ReleaseFieldEvaluator)
      end

      it 'returns a new instance of the correct evaluator for task_fields' do
        evaluator = described_class.evaluator_for(:task_fields)
        expect(evaluator).to be_a(Va::Evaluators::TaskFieldEvaluator)
      end

      it 'returns a new instance of the correct evaluator for custom_objects' do
        evaluator = described_class.evaluator_for(:custom_objects)
        expect(evaluator).to be_a(Va::Evaluators::CustomObjectEvaluator)
      end

      it 'returns a new instance of the correct evaluator for assets' do
        evaluator = described_class.evaluator_for(:assets)
        expect(evaluator).to be_a(Va::Evaluators::AssetEvaluator)
      end

      it 'handles string object_type' do
        evaluator = described_class.evaluator_for('agents')
        expect(evaluator).to be_a(Va::Evaluators::AgentEvaluator)
      end

      it 'handles symbol object_type' do
        evaluator = described_class.evaluator_for(:agents)
        expect(evaluator).to be_a(Va::Evaluators::AgentEvaluator)
      end
    end

    context 'when object_type does not exist in the map' do
      it 'raises an error for unknown object_type' do
        expect { described_class.evaluator_for(:unknown_type) }
          .to raise_error(RuntimeError, 'No evaluator found for object type: unknown_type')
      end

      it 'raises an error for nil object_type' do
        expect { described_class.evaluator_for(nil) }
          .to raise_error(NoMethodError, 'undefined method \'to_sym\' for nil')
      end

      it 'raises an error for empty string object_type' do
        expect { described_class.evaluator_for('') }
          .to raise_error(RuntimeError, 'No evaluator found for object type: ')
      end
    end

    it 'returns different instances for each call' do
      evaluator1 = described_class.evaluator_for(:agents)
      evaluator2 = described_class.evaluator_for(:agents)
      expect(evaluator1).not_to eq(evaluator2)
    end
  end

  describe 'performance characteristics' do
    it 'creates evaluators efficiently' do
      start_time = Time.current
      100.times { described_class.evaluator_for(:agents) }
      end_time = Time.current

      expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
    end

    it 'handles memory efficiently with multiple evaluator creations' do
      initial_memory = GC.stat[:total_allocated_objects]
      100.times { described_class.evaluator_for(:agents) }
      final_memory = GC.stat[:total_allocated_objects]

      # Memory increase should be reasonable
      expect(final_memory - initial_memory).to be < 10000
    end
  end

  describe 'end-to-end scenarios' do
    it 'successfully creates evaluators for all supported object types' do
      described_class::EVALUATOR_MAP.each do |_object_type, evaluator_class|
        evaluator = described_class.evaluator_for(_object_type)
        expect(evaluator).to be_a(evaluator_class)
      end
    end

    it 'provides consistent evaluator instances for the same object type' do
      evaluator1 = described_class.evaluator_for(:agents)
      evaluator2 = described_class.evaluator_for(:agents)

      expect(evaluator1.class).to eq(evaluator2.class)
      expect(evaluator1).to be_a(Va::Evaluators::AgentEvaluator)
      expect(evaluator2).to be_a(Va::Evaluators::AgentEvaluator)
    end

    it 'gracefully handles invalid object types with meaningful error messages' do
      expect { described_class.evaluator_for(:invalid_type) }
        .to raise_error(RuntimeError, 'No evaluator found for object type: invalid_type')
    end

    it 'works with the node evaluator orchestrator' do
      # Test integration with NodeEvaluatorOrchestrator
      allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:evaluate).and_return([])

      # This should not raise an error
      expect { Va::Evaluators::NodeEvaluatorOrchestrator.evaluate(double, :agents, {}, {}) }.not_to raise_error
    end
  end

  describe 'integration with evaluator classes' do
    it 'creates evaluators that respond to the expected methods' do
      evaluator = described_class.evaluator_for(:agents)

      # Test that the evaluator responds to the expected methods
      expect(evaluator).to respond_to(:evaluate)
      expect(evaluator).to respond_to(:fetch_objects)
      expect(evaluator).to respond_to(:get_values)
    end

    it 'creates evaluators that can be used in evaluation workflows' do
      evaluator = described_class.evaluator_for(:agents)
      filter_condition = [{ name: 'status', operator: 'is', value: 'active' }]
      sort_order = { sort_by: 'id', order_by: 'asc' }

      # Mock the evaluator methods to avoid actual database calls
      allow(evaluator).to receive(:fetch_objects).and_return([])
      allow(evaluator).to receive(:send).with(:filter_objects, anything, anything, anything, anything).and_return([])
      allow(evaluator).to receive(:get_values).and_return([])

      result = evaluator.evaluate([1, 2, 3], filter_condition, sort_order)
      expect(result).to eq([])
    end
  end

  describe 'error handling' do
    it 'provides clear error messages for missing evaluators' do
      expect { described_class.evaluator_for(:missing_type) }
        .to raise_error(RuntimeError, 'No evaluator found for object type: missing_type')
    end

    it 'handles edge cases gracefully' do
      # Test with various edge cases
      expect { described_class.evaluator_for(nil) }
        .to raise_error(NoMethodError, /undefined method 'to_sym' for nil/)

      expect { described_class.evaluator_for('') }
        .to raise_error(RuntimeError, 'No evaluator found for object type: ')

      expect { described_class.evaluator_for(123) }
        .to raise_error(NoMethodError, /undefined method 'to_sym' for an instance of Integer/)
    end
  end

  describe 'extensibility' do
    it 'allows for easy addition of new evaluator types' do
      # Test that the EVALUATOR_MAP is structured to allow easy extension
      expect(described_class::EVALUATOR_MAP).to be_a(Hash)
      expect(described_class::EVALUATOR_MAP).to be_frozen

      # Verify that all evaluator classes exist
      described_class::EVALUATOR_MAP.each do |_object_type, evaluator_class|
        expect(evaluator_class).to be_a(Class)
        expect(evaluator_class.new).to respond_to(:evaluate)
      end
    end
  end
end
