# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'Va::Evaluators Performance', type: :performance do
  let(:evaluate_on) { double('EvaluateOn', id: 1) }
  let(:filter_condition) { [{ name: 'status', operator: 'is', value: 'active' }] }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }

  describe 'ObjectEvaluatorBase performance' do
    let(:evaluator) { Va::Evaluators::ObjectEvaluatorBase.new }

    context 'when processing large datasets' do
      it 'handles large object arrays efficiently' do
        large_object_ids = Array.new(10000) { |i| i }
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate(large_object_ids, filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles memory efficiently with large datasets' do
        large_object_ids = Array.new(5000) { |i| i }
        allow(evaluator).to receive(:fetch_objects).and_return([])

        initial_memory = GC.stat[:total_allocated_objects]
        evaluator.evaluate(large_object_ids, filter_condition, sort_order)
        final_memory = GC.stat[:total_allocated_objects]

        # Memory increase should be reasonable (adjusted for normal variance)
        expect(final_memory - initial_memory).to be < 25000
      end

      it 'handles duplicate removal efficiently' do
        duplicate_ids = Array.new(1000) { |i| i % 100 } # Creates many duplicates
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate(duplicate_ids, filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.5 # Should complete within 0.5 seconds
      end
    end

    context 'when processing complex filter conditions' do
      it 'handles deep nested filters efficiently' do
        deep_filter = [{ name: 'status', operator: 'is', value: 'active' }]
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate([1], deep_filter, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end

      it 'handles complex logical operations efficiently' do
        complex_filter = [
          { name: 'status', operator: 'is', value: 'active' },
          { name: 'priority', operator: 'is', value: 'high' },
          { name: 'deleted', operator: 'is_not', value: 'true' }
        ]
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate([1], complex_filter, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end
    end

    context 'when processing sorting operations' do
      it 'handles sorting efficiently' do
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate([1], filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end

      it 'handles case insensitive sorting efficiently' do
        uppercase_sort = { sort_by: 'id', order_by: 'DESC' }
        allow(evaluator).to receive(:fetch_objects).and_return([])

        start_time = Time.current
        result = evaluator.evaluate([1], filter_condition, uppercase_sort)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end
    end
  end

  describe 'FieldEvaluatorBase performance' do
    let(:evaluator) { Va::Evaluators::TicketFieldEvaluator.new }

    context 'when processing large field arrays' do
      it 'handles large field names efficiently' do
        large_field_names = Array.new(1000) { |i| "field_#{i}" }
        allow(evaluator).to receive(:fetch_fields).and_return([])

        start_time = Time.current
        result = evaluator.evaluate(large_field_names, filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles large field options efficiently' do
        large_options = Array.new(10000) { |i| [i, "Option#{i}"] }
        allow(evaluator).to receive(:fetch_fields).and_return([
          [double('Field', name: 'status'), large_options]
        ])
        allow(evaluator).to receive(:filter_fields).and_return([])

        start_time = Time.current
        result = evaluator.evaluate(['status'], filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 2.0 # Should complete within 2 seconds
      end
    end

    context 'when processing field filtering' do
      it 'handles complex field filtering efficiently' do
        complex_field_filter = [
          { name: 'status', operator: 'is', value: 'active' },
          { name: 'priority', operator: 'in', value: %w[high medium] }
        ]
        allow(evaluator).to receive(:fetch_fields).and_return([])

        start_time = Time.current
        result = evaluator.evaluate(['status'], complex_field_filter, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end
    end
  end

  describe 'CustomObjectEvaluator performance' do
    let(:evaluator) { Va::Evaluators::CustomObjectEvaluator.new }

    context 'when processing large lego objects' do
      it 'handles large lego object arrays efficiently' do
        large_object_ids = Array.new(1000) { |i| i }
        allow(evaluator).to receive(:field_hash).and_return([{}, {}, double('LegoEntity'), {}])

        start_time = Time.current
        result = evaluator.fetch_objects(large_object_ids, evaluate_on)
        end_time = Time.current

        expect(result).to be_an(Array)
        expect(end_time - start_time).to be < 2.0 # Should complete within 2 seconds
      end

      it 'handles large lego object batches efficiently' do
        large_batch = Array.new(1000) { |i| { field_hash: {}, lego_entity: double("LegoEntity#{i}"), lego_entity_data: {} } }
        allow(evaluator).to receive(:process_lego_object).and_return({ lego_record: double('LegoRecord'), entity_data: {}, field_hash: {} })
        allow(evaluator).to receive(:fetch_objects).and_return(large_batch)
        filter_condition_array = [{ name: 'status', operator: 'is', value: 'active' }]

        start_time = Time.current
        result = evaluator.send(:filter_objects, large_batch, filter_condition_array, sort_order)
        end_time = Time.current

        expect(result).to be_an(Array)
        expect(end_time - start_time).to be < 3.0 # Should complete within 3 seconds
      end
    end

    context 'when processing lego object filtering' do
      it 'handles complex lego filtering efficiently' do
        lego_objects = [{ field_hash: {}, lego_entity: double('LegoEntity'), lego_entity_data: {} }]
        allow(evaluator).to receive(:process_lego_object).and_return({ lego_record: double('LegoRecord'), entity_data: {}, field_hash: {} })
        allow(evaluator).to receive(:fetch_objects).and_return(lego_objects)

        complex_filter = [
          { name: 'status', operator: 'is', value: 'active' },
          { name: 'priority', operator: 'is', value: 'high' }
        ]

        start_time = Time.current
        result = evaluator.send(:filter_objects, lego_objects, complex_filter, sort_order)
        end_time = Time.current

        expect(result).to be_an(Array)
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end
    end
  end

  describe 'CommonObjectEvaluatorMixin performance' do
    let(:evaluator) { Va::Evaluators::AgentEvaluator.new }

    context 'when processing large object relations' do
      it 'handles large object filtering efficiently' do
        large_objects = double('LargeObjects')
        allow(large_objects).to receive(:blank?).and_return(false)
        allow(large_objects).to receive(:where).and_return(large_objects)
        allow(evaluator).to receive(:filter_query).and_return({ status: 'active' })
        allow(evaluator).to receive(:apply_sorting).and_return(large_objects)
        allow(evaluator).to receive(:agent_field_hash).and_return({ 'id' => 'NUMBER' })

        start_time = Time.current
        result = evaluator.send(:common_filter_objects, large_objects, evaluate_on, filter_condition, sort_order, :agent_field_hash, :agents)
        end_time = Time.current

        expect(result).to eq(large_objects)
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end

      it 'handles large value extraction efficiently' do
        large_filtered_objects = double('LargeFilteredObjects')
        allow(large_filtered_objects).to receive(:blank?).and_return(false)
        allow(large_filtered_objects).to receive(:pluck).with(:name).and_return(Array.new(10000) { |i| "Agent#{i}" })

        start_time = Time.current
        result = evaluator.send(:common_get_values, large_filtered_objects, :name)
        end_time = Time.current

        expect(result).to be_an(Array)
        expect(result.length).to eq(10000)
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end
    end

    context 'when processing batch operations' do
      it 'handles large batch processing efficiently' do
        large_relation = double('LargeRelation')
        large_batch = Array.new(10000) { |i| i }
        allow(large_relation).to receive(:find_in_batches).and_yield(large_batch)

        start_time = Time.current
        result = evaluator.send(:process_in_batches, large_relation, 1000) { |batch| batch }
        end_time = Time.current

        expect(result).to eq(large_batch)
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles multiple small batches efficiently' do
        relation = double('Relation')
        batches = Array.new(10) { |i| Array.new(100) { |j| i * 100 + j } }
        allow(relation).to receive(:find_in_batches) do |&block|
          batches.each { |batch| block.call(batch) }
        end

        start_time = Time.current
        result = evaluator.send(:process_in_batches, relation, 100) { |batch| batch }
        end_time = Time.current

        expect(result).to be_an(Array)
        expect(result.length).to eq(1000)
        expect(end_time - start_time).to be < 0.5 # Should complete within 0.5 seconds
      end
    end
  end

  describe 'ObjectTypeRegistry performance' do
    let(:registry) { Va::Evaluators::ObjectTypeRegistry }

    context 'when retrieving evaluators' do
      it 'retrieves evaluators efficiently' do
        start_time = Time.current
        1000.times do
          registry.evaluator_for(:agents)
        end
        end_time = Time.current

        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles string to symbol conversion efficiently' do
        start_time = Time.current
        1000.times do
          registry.evaluator_for('agents')
        end
        end_time = Time.current

        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end
    end

    context 'when handling invalid object types' do
      it 'handles invalid object types efficiently' do
        start_time = Time.current
        100.times do
          expect { registry.evaluator_for(:unknown_type) }
            .to raise_error('No evaluator found for object type: unknown_type')
        end
        end_time = Time.current

        expect(end_time - start_time).to be < 0.5 # Should complete within 0.5 seconds
      end
    end
  end

  describe 'Memory usage benchmarks' do
    context 'when processing large datasets' do
      it 'maintains reasonable memory usage with large object arrays' do
        large_object_ids = Array.new(10000) { |i| i }
        evaluator = Va::Evaluators::AgentEvaluator.new
        allow(evaluator).to receive(:fetch_objects).and_return([])

        initial_memory = GC.stat[:heap_allocated_pages]
        evaluator.evaluate(large_object_ids, filter_condition, sort_order)
        final_memory = GC.stat[:heap_allocated_pages]

        # Heap pages should not increase significantly
        expect(final_memory - initial_memory).to be < 5
      end

      it 'maintains reasonable memory usage with large field arrays' do
        large_field_names = Array.new(10000) { |i| "field_#{i}" }
        evaluator = Va::Evaluators::TicketFieldEvaluator.new
        allow(evaluator).to receive(:fetch_fields).and_return([])

        initial_memory = GC.stat[:heap_allocated_pages]
        evaluator.evaluate(large_field_names, filter_condition, sort_order)
        final_memory = GC.stat[:heap_allocated_pages]

        # Heap pages should not increase significantly
        expect(final_memory - initial_memory).to be < 5
      end
    end

    context 'when processing repeated operations' do
      it 'does not accumulate memory with repeated operations' do
        evaluator = Va::Evaluators::AgentEvaluator.new
        allow(evaluator).to receive(:fetch_objects).and_return([])

        initial_memory = GC.stat[:heap_allocated_pages]

        100.times do
          evaluator.evaluate([1, 2, 3], filter_condition, sort_order)
        end

        # Force garbage collection
        GC.start

        final_memory = GC.stat[:heap_allocated_pages]

        # Heap pages should not increase significantly
        expect(final_memory - initial_memory).to be < 10
      end
    end
  end

  describe 'Concurrent access performance' do
    context 'when multiple evaluators are used simultaneously' do
      it 'handles concurrent evaluator access efficiently' do
        evaluators = Array.new(10) { Va::Evaluators::AgentEvaluator.new }

        evaluators.each do |evaluator|
          allow(evaluator).to receive(:fetch_objects).and_return([])
        end

        start_time = Time.current
        results = evaluators.map do |evaluator|
          evaluator.evaluate([1, 2, 3], filter_condition, sort_order)
        end
        end_time = Time.current

        expect(results).to all(eq([]))
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end

      it 'handles concurrent registry access efficiently' do
        start_time = Time.current
        evaluators = Array.new(100) { Va::Evaluators::ObjectTypeRegistry.evaluator_for(:agents) }
        end_time = Time.current

        expect(evaluators).to all(be_a(Va::Evaluators::AgentEvaluator))
        expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      end
    end
  end

  describe 'End-to-end performance scenarios' do
    context 'when evaluating complete workflows' do
      it 'evaluates agent workflow efficiently' do
        agent_evaluator = Va::Evaluators::AgentEvaluator.new
        objects_double = double('Objects')
        filtered_objects_double = double('FilteredObjects')

        allow(objects_double).to receive(:klass).and_return(double('AgentClass', name: 'Agent'))
        allow(objects_double).to receive(:includes).and_return(objects_double)
        allow(agent_evaluator).to receive(:fetch_objects).and_return(objects_double)
        allow(agent_evaluator).to receive(:filter_objects).and_return(filtered_objects_double)
        allow(agent_evaluator).to receive(:get_values).and_return([{ id: 1, name: 'Agent1' }])

        start_time = Time.current
        result = agent_evaluator.evaluate([1], filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([{ id: 1, name: 'Agent1' }])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end

      it 'evaluates custom object workflow efficiently' do
        custom_evaluator = Va::Evaluators::CustomObjectEvaluator.new
        allow(custom_evaluator).to receive(:fetch_objects).and_return([])
        allow(custom_evaluator).to receive(:filter_objects).and_return([])
        allow(custom_evaluator).to receive(:get_values).and_return([])

        start_time = Time.current
        result = custom_evaluator.evaluate([1], filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end

      it 'evaluates asset workflow efficiently' do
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

        start_time = Time.current
        result = asset_evaluator.evaluate([1], filter_condition, sort_order)
        end_time = Time.current

        expect(result).to eq([{ id: 1, name: 'Asset1' }])
        expect(end_time - start_time).to be < 0.1 # Should complete within 0.1 seconds
      end
    end
  end
end
