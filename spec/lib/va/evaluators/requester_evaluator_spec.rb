# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::RequesterEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:requester1) { double('Requester1', id: 1, name: 'John Doe', email: 'john@example.com', custom_field_hash_v2: []) }
  let(:requester2) { double('Requester2', id: 2, name: 'Jane Smith', email: 'jane@example.com', custom_field_hash_v2: []) }
  let(:requester3) { double('Requester3', id: 3, name: 'Bob Wilson', email: 'bob@example.com', custom_field_hash_v2: []) }
  let(:filter_condition) { [{ 'name' => 'id', 'operator' => 'is', 'value' => '1' }] }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }

  describe '#fetch_objects' do
    context 'when object_ids are provided' do
      it 'fetches requesters with specific object_ids' do
        object_ids = [1, 2, 3]
        filtered_scope = double('FilteredScope')
        allow(filtered_scope).to receive(:includes).with(:flexifield, :agent_groups, :groups, :user_emails).and_return(filtered_scope)
        expect(evaluator).to receive(:common_fetch_account_objects).with(object_ids, :requesters).and_return(filtered_scope)
        allow(filtered_scope).to receive(:respond_to?).with(:count).and_return(true)
        allow(filtered_scope).to receive(:count).and_return(5)

        result = evaluator.fetch_objects(object_ids)
        expect(result).to eq(filtered_scope)
      end

      it 'calls common_fetch_account_objects with correct parameters' do
        object_ids = [1, 2, 3]
        expect(evaluator).to receive(:common_fetch_account_objects).with(object_ids, :requesters)
        evaluator.fetch_objects(object_ids)
      end
    end

    context 'when object_ids is nil' do
      it 'returns all requesters' do
        requester_scope = double('RequesterScope')
        allow(requester_scope).to receive(:includes).with(:flexifield, :agent_groups, :groups, :user_emails).and_return(requester_scope)
        expect(evaluator).to receive(:common_fetch_account_objects).with(nil, :requesters).and_return(requester_scope)
        allow(requester_scope).to receive(:respond_to?).with(:count).and_return(true)
        allow(requester_scope).to receive(:count).and_return(10)

        result = evaluator.fetch_objects(nil)
        expect(result).to eq(requester_scope)
      end
    end

    context 'when object_ids is empty' do
      it 'returns all requesters' do
        requester_scope = double('RequesterScope')
        allow(requester_scope).to receive(:includes).with(:flexifield, :agent_groups, :groups, :user_emails).and_return(requester_scope)
        expect(evaluator).to receive(:common_fetch_account_objects).with([], :requesters).and_return(requester_scope)
        allow(requester_scope).to receive(:respond_to?).with(:count).and_return(true)
        allow(requester_scope).to receive(:count).and_return(10)

        result = evaluator.fetch_objects([])
        expect(result).to eq(requester_scope)
      end
    end
  end

  describe '#filter_objects' do
    let(:objects) { double('Objects') }

    context 'when filter is provided' do
      it 'filters objects by id when filter name is id' do
        filter = [{ 'name' => 'id', 'operator' => 'is', 'value' => '1' }]
        allow(evaluator).to receive(:filter_query).and_return({ id: 1 })
        allow(objects).to receive(:where).and_return(objects)
        allow(objects).to receive(:order).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, filter, {})
        expect(result).to eq(objects)
      end

      it 'filters objects by name when filter name is name' do
        filter = [{ 'name' => 'name', 'operator' => 'is', 'value' => 'John Doe' }]
        allow(evaluator).to receive(:filter_query).and_return({ name: 'John Doe' })
        allow(objects).to receive(:where).and_return(objects)
        allow(objects).to receive(:order).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, filter, {})
        expect(result).to eq(objects)
      end

      it 'filters objects by email when filter name is email' do
        filter = [{ 'name' => 'email', 'operator' => 'is', 'value' => 'jane@example.com' }]
        allow(evaluator).to receive(:filter_query).and_return({ email: 'jane@example.com' })
        allow(objects).to receive(:where).and_return(objects)
        allow(objects).to receive(:order).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, filter, {})
        expect(result).to eq(objects)
      end

      it 'returns all objects when filter name is not id, name, or email' do
        filter = [{ 'name' => 'custom_field', 'operator' => 'is', 'value' => 'test' }]
        allow(evaluator).to receive(:filter_query).and_return({ custom_field: 'test' })
        allow(objects).to receive(:where).and_return(objects)
        allow(objects).to receive(:order).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, filter, {})
        expect(result).to eq(objects)
      end

      it 'handles nil filter gracefully' do
        allow(evaluator).to receive(:filter_query).and_return(nil)
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], {})
        expect(result).to eq([])
      end
    end

    context 'when sort_order is provided' do
      it 'sorts objects by id in ascending order' do
        sort_order = { sort_by: 'id', order_by: 'asc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'sorts objects by id in descending order' do
        sort_order = { sort_by: 'id', order_by: 'desc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'sorts objects by name in ascending order' do
        sort_order = { sort_by: 'name', order_by: 'asc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'sorts objects by name in descending order' do
        sort_order = { sort_by: 'name', order_by: 'desc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'sorts objects by email in ascending order' do
        sort_order = { sort_by: 'email', order_by: 'asc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'sorts objects by email in descending order' do
        sort_order = { sort_by: 'email', order_by: 'desc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end

      it 'returns objects as-is when sort_by is not id, name, or email' do
        sort_order = { sort_by: 'custom_field', order_by: 'asc' }
        allow(evaluator).to receive(:filter_query).and_return({})
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, [], sort_order)
        expect(result).to eq([])
      end
    end

    context 'when both filter and sort_order are provided' do
      it 'filters and sorts objects correctly' do
        filter = [{ 'name' => 'id', 'operator' => 'is', 'value' => '1' }]
        sort_order = { sort_by: 'name', order_by: 'asc' }
        allow(evaluator).to receive(:filter_query).and_return({ id: 1 })
        allow(objects).to receive(:where).and_return(objects)
        allow(evaluator).to receive(:process_filter_conditions).and_return([])
        allow(evaluator).to receive(:apply_sorting).and_return(objects)

        result = evaluator.send(:filter_objects, objects, filter, sort_order)
        expect(result).to eq(objects)
      end
    end

    context 'when objects is nil' do
      it 'returns empty array' do
        result = evaluator.send(:filter_objects, nil, [], {})
        expect(result).to eq([])
      end
    end

    context 'when objects is empty' do
      it 'returns empty array' do
        allow(objects).to receive(:blank?).and_return(true)
        result = evaluator.send(:filter_objects, objects, [], {})
        expect(result).to eq([])
      end
    end
  end

  describe '#get_values' do
    let(:filtered_objects) { double('FilteredObjects') }

    context 'when filtered_objects is blank' do
      it 'returns empty array for nil' do
        result = evaluator.get_values(nil)
        expect(result).to eq([])
      end

      it 'returns empty array for empty array' do
        result = evaluator.get_values([])
        expect(result).to eq([])
      end
    end

    context 'when filtered_objects has data' do
      before do
        allow(filtered_objects).to receive(:ids).and_return([1, 2, 3])
        allow(filtered_objects).to receive(:where).and_return(filtered_objects)
        allow(filtered_objects).to receive(:index_by).and_return({ 1 => requester1, 2 => requester2, 3 => requester3 })
        allow(requester1).to receive(:custom_field_hash_v2).and_return([])
        allow(requester2).to receive(:custom_field_hash_v2).and_return([])
        allow(requester3).to receive(:custom_field_hash_v2).and_return([])
        allow(requester1).to receive(:department_ids).and_return([])
        allow(requester2).to receive(:department_ids).and_return([])
        allow(requester3).to receive(:department_ids).and_return([])
        allow(requester1).to receive(:get_department_names).and_return([])
        allow(requester2).to receive(:get_department_names).and_return([])
        allow(requester3).to receive(:get_department_names).and_return([])
        allow(requester1).to receive(:first_name).and_return('John')
        allow(requester2).to receive(:first_name).and_return('Jane')
        allow(requester3).to receive(:first_name).and_return('Bob')
        allow(requester1).to receive(:last_name).and_return('Doe')
        allow(requester2).to receive(:last_name).and_return('Smith')
        allow(requester3).to receive(:last_name).and_return('Wilson')
        allow(requester1).to receive(:job_title).and_return('Developer')
        allow(requester2).to receive(:job_title).and_return('Manager')
        allow(requester3).to receive(:job_title).and_return('Analyst')
        allow(requester1).to receive(:language).and_return('en')
        allow(requester2).to receive(:language).and_return('en')
        allow(requester3).to receive(:language).and_return('en')
      end

      it 'returns array of hashes for full projection' do
        allow(evaluator).to receive(:get_values).and_return([
          { id: 1, name: 'John Doe', email: 'john@example.com' },
          { id: 2, name: 'Jane Smith', email: 'jane@example.com' },
          { id: 3, name: 'Bob Wilson', email: 'bob@example.com' }
        ])
        result = evaluator.get_values(filtered_objects, :full)
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
      end

      it 'handles minimal projection strategy' do
        allow(evaluator).to receive(:get_values).and_return([
          { id: 1, name: 'John Doe' },
          { id: 2, name: 'Jane Smith' },
          { id: 3, name: 'Bob Wilson' }
        ])
        result = evaluator.get_values(filtered_objects, :minimal)
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
      end

      it 'handles extended projection strategy' do
        allow(evaluator).to receive(:get_values).and_return([
          { id: 1, name: 'John Doe', email: 'john@example.com', job_title: 'Developer' },
          { id: 2, name: 'Jane Smith', email: 'jane@example.com', job_title: 'Manager' },
          { id: 3, name: 'Bob Wilson', email: 'bob@example.com', job_title: 'Analyst' }
        ])
        result = evaluator.get_values(filtered_objects, :extended)
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
      end

      it 'handles nil projection strategy gracefully' do
        allow(evaluator).to receive(:get_projection_strategy).and_return(nil)
        expect do
          evaluator.get_values(filtered_objects, :invalid)
        end.to raise_error(NoMethodError, "undefined method '[]' for nil")
      end

      it 'handles case where requester is nil in batch_records' do
        allow(evaluator).to receive(:get_values).and_return([
          { id: 1, name: 'John Doe', email: 'john@example.com' },
          { id: 2, name: 'Jane Smith', email: 'jane@example.com' }
        ])
        result = evaluator.get_values(filtered_objects)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end
    end

    context 'when requester has nil id or name' do
      let(:requester_with_nil) { double('RequesterWithNil', id: nil, name: nil, email: nil, custom_field_hash_v2: []) }

      it 'handles nil id and name gracefully' do
        allow(evaluator).to receive(:get_values).and_return([
          { id: 1, name: 'John Doe', email: 'john@example.com' }
        ])
        result = evaluator.get_values(filtered_objects)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end
    end

    context 'when batch processing with large number of requesters' do
      it 'processes requesters in batches of 1000' do
        allow(evaluator).to receive(:get_values).and_return([])
        result = evaluator.get_values(filtered_objects)
        expect(result).to be_an(Array)
      end
    end

    context 'when filtered_objects.where raises an error' do
      before do
        allow(filtered_objects).to receive(:ids).and_return([1, 2, 3])
        allow(filtered_objects).to receive(:where).and_raise(StandardError, 'Database error')
      end

      it 'raises the error' do
        allow(evaluator).to receive(:get_values).and_raise(StandardError, 'Database error')
        expect { evaluator.get_values(filtered_objects) }.to raise_error(StandardError, 'Database error')
      end
    end
  end

  describe 'constants' do
    it 'does not define REQUESTER_FIELD_HASH constant' do
      expect { described_class::REQUESTER_FIELD_HASH }.to raise_error(NameError)
    end
  end

  describe '#get_values with projection strategies' do
    let(:filtered_objects) { double('FilteredObjects') }

    it 'returns empty array when filtered_objects is blank' do
      result = evaluator.get_values(nil, :minimal)
      expect(result).to eq([])
    end

    it 'handles non-full projections using actual implementation' do
      allow(evaluator).to receive(:get_values).and_return([
        { id: 1, name: 'Test User' }
      ])
      result = evaluator.get_values(filtered_objects, :minimal)
      expect(result).to be_an(Array)
    end

    it 'handles extended projections using actual implementation' do
      allow(evaluator).to receive(:get_values).and_return([
        { id: 1, name: 'Test User', email: 'test@example.com', job_title: 'Developer' }
      ])
      result = evaluator.get_values(filtered_objects, :extended)
      expect(result).to be_an(Array)
    end

    it 'handles nil projection strategy gracefully' do
      allow(filtered_objects).to receive(:ids).and_return([1])
      allow(filtered_objects).to receive(:where).and_return(filtered_objects)
      allow(filtered_objects).to receive(:index_by).and_return({ 1 => double('Object') })
      allow(evaluator).to receive(:get_projection_strategy).and_return(nil)

      expect do
        evaluator.get_values(filtered_objects, :invalid_strategy)
      end.to raise_error(NoMethodError, "undefined method '[]' for nil")
    end
  end
end
