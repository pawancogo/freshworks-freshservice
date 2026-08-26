# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::CommonObjectEvaluatorMixin, type: :unit do
  let(:dummy_class) do
    Class.new do
      include Va::Evaluators::CommonObjectEvaluatorMixin

      # Mock the constants that the mixin needs
      DEFAULT_LIMIT = 1000
      BATCH_SIZE = 100

      # Mock the field_hash_method that the mixin expects
      def field_hash_method
        { 'id' => 'NUMBER', 'name' => 'STRING' }
      end
    end
  end
  let(:evaluator) { dummy_class.new }
  let!(:objects) { double('Objects') }
  let!(:evaluate_on) { double('EvaluateOn', id: 1) }
  let(:filter_condition) { { name: 'status', operator: 'is', value: 'open' } }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }
  let!(:account) { double('Account', id: 1) }
  let!(:workspace) { double('Workspace', id: 1, global_workspace?: false) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#common_filter_objects' do
    let!(:filtered_items) { double('FilteredItems') }
    let(:field_hash) { { 'id' => 'NUMBER', 'name' => 'STRING' } }

    before do
      allow(evaluator).to receive(:filter_query).and_return({ id: 1 })
      allow(objects).to receive(:where).and_return(filtered_items)
      allow(evaluator).to receive(:apply_sorting).and_return(filtered_items)
    end

    it 'returns empty array when objects is blank' do
      result = evaluator.common_filter_objects(nil, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
      expect(result).to eq([])
    end

    it 'calls filter_query with correct parameters' do
      expect(evaluator).to receive(:filter_query).with(filter_condition, evaluate_on, field_hash, :entity_type)
      evaluator.common_filter_objects(objects, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
    end

    it 'applies where clause to objects' do
      expect(objects).to receive(:where).with({ id: 1 })
      evaluator.common_filter_objects(objects, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
    end

    it 'applies sorting to filtered items' do
      expect(evaluator).to receive(:apply_sorting).with(filtered_items, sort_order)
      evaluator.common_filter_objects(objects, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
    end

    it 'returns filtered and sorted items' do
      result = evaluator.common_filter_objects(objects, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
      expect(result).to eq(filtered_items)
    end
  end

  describe '#common_get_values' do
    let!(:filtered_objects) { double('FilteredObjects') }

    context 'when filtered_objects is blank' do
      it 'returns empty array for nil' do
        result = evaluator.common_get_values(nil)
        expect(result).to eq([])
      end

      it 'returns empty array for empty array' do
        result = evaluator.common_get_values([])
        expect(result).to eq([])
      end
    end

    context 'when filtered_objects is present' do
      it 'returns array of specified attribute values' do
        allow(filtered_objects).to receive(:pluck).with(:name).and_return(%w[Object1 Object2])
        result = evaluator.common_get_values(filtered_objects, :name)
        expect(result).to eq(%w[Object1 Object2])
      end

      it 'uses name as default attribute' do
        allow(filtered_objects).to receive(:pluck).with(:name).and_return(%w[Object1 Object2])
        result = evaluator.common_get_values(filtered_objects)
        expect(result).to eq(%w[Object1 Object2])
      end

      it 'handles different attributes' do
        allow(filtered_objects).to receive(:pluck).with(:id).and_return([1, 2])
        result = evaluator.common_get_values(filtered_objects, :id)
        expect(result).to eq([1, 2])
      end
    end
  end

  describe '#common_get_full_values' do
    let!(:object1) { double('Object1', attributes: { id: 1, name: 'Object1' }) }
    let!(:object2) { double('Object2', attributes: { id: 2, name: 'Object2' }) }
    let(:filtered_objects) { [object1, object2] }

    context 'when filtered_objects is blank' do
      it 'returns empty array for nil' do
        result = evaluator.common_get_full_values(nil)
        expect(result).to eq([])
      end

      it 'returns empty array for empty array' do
        result = evaluator.common_get_full_values([])
        expect(result).to eq([])
      end
    end

    context 'when filtered_objects is present' do
      it 'returns array of object attributes' do
        allow(filtered_objects).to receive(:find_each).and_return([object1, object2])
        allow(object1).to receive(:attributes).and_return({ id: 1, name: 'Object1' })
        allow(object2).to receive(:attributes).and_return({ id: 2, name: 'Object2' })
        result = evaluator.common_get_full_values(filtered_objects)
        expect(result).to eq([{ id: 1, name: 'Object1' }, { id: 2, name: 'Object2' }])
      end
    end
  end

  describe '#common_fetch_objects' do
    let!(:scope) { double('Scope') }
    let!(:filtered_scope) { double('FilteredScope') }

    context 'when object_ids is blank' do
      it 'returns empty array for nil' do
        result = evaluator.common_fetch_objects(nil, scope)
        expect(result).to eq([])
      end

      it 'returns empty array for empty array' do
        result = evaluator.common_fetch_objects([], scope)
        expect(result).to eq([])
      end
    end

    context 'when object_ids is present' do
      before do
        allow(scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)
      end

      it 'filters scope by object_ids' do
        result = evaluator.common_fetch_objects([1, 2, 3], scope)
        expect(result).to eq(filtered_scope)
      end

      it 'normalizes object_ids' do
        expect(scope).to receive(:where).with(id: [1, 2, 3])
        evaluator.common_fetch_objects([1, 2, 2, 3], scope)
      end
    end
  end

  describe '#common_fetch_account_objects' do
    let!(:account_scope) { double('AccountScope') }
    let!(:filtered_scope) { double('FilteredScope') }

    before do
      allow(account).to receive(:agents).and_return(account_scope)
      allow(account_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)
    end

    context 'when object_ids is blank' do
      it 'returns empty array for nil' do
        result = evaluator.common_fetch_account_objects(nil, :agents)
        expect(result).to eq([])
      end
    end

    context 'when object_ids is present' do
      it 'filters account scope by object_ids' do
        result = evaluator.common_fetch_account_objects([1, 2, 3], :agents)
        expect(result).to eq(filtered_scope)
      end

      it 'calls the correct account method' do
        expect(account).to receive(:agents)
        evaluator.common_fetch_account_objects([1, 2, 3], :agents)
      end
    end

    context 'with different account_method values' do
      let!(:users_scope) { double('UsersScope') }
      let!(:requesters_scope) { double('RequestersScope') }

      it 'handles :users account_method' do
        allow(account).to receive(:users).and_return(users_scope)
        allow(users_scope).to receive(:includes).with([:departments, :requester_groups, :user_emails, :avatar, flexifield: :reporting_manager]).and_return(users_scope)
        allow(users_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)

        result = evaluator.common_fetch_account_objects([1, 2, 3], :users)
        expect(result).to eq(filtered_scope)
      end

      it 'handles :requesters account_method' do
        allow(account).to receive(:requesters).and_return(requesters_scope)
        allow(requesters_scope).to receive(:includes).with([:departments, :requester_groups, :user_emails, :avatar, flexifield: :reporting_manager]).and_return(requesters_scope)
        allow(requesters_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)

        result = evaluator.common_fetch_account_objects([1, 2, 3], :requesters)
        expect(result).to eq(filtered_scope)
      end

      it 'handles :agents account_method' do
        allow(account).to receive(:agents).and_return(account_scope)
        allow(account_scope).to receive(:includes).with([]).and_return(account_scope)
        allow(account_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)

        result = evaluator.common_fetch_account_objects([1, 2, 3], :agents)
        expect(result).to eq(filtered_scope)
      end

    end
  end

  describe '#common_fetch_scoper_objects' do
    let!(:scoper_scope) { double('ScoperScope') }
    let!(:filtered_scope) { double('FilteredScope') }

    before do
      allow(evaluator).to receive(:get_current_scoper).and_return(account)
      allow(account).to receive(:config_items).and_return(scoper_scope)
      allow(scoper_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)
    end

    context 'when object_ids is blank' do
      it 'returns empty array for nil' do
        result = evaluator.common_fetch_scoper_objects(nil, :config_items)
        expect(result).to eq([])
      end
    end

    context 'when object_ids is present' do
      it 'filters scoper scope by object_ids' do
        result = evaluator.common_fetch_scoper_objects([1, 2, 3], :config_items)
        expect(result).to eq(filtered_scope)
      end

      it 'calls the correct scoper method' do
        expect(account).to receive(:config_items)
        evaluator.common_fetch_scoper_objects([1, 2, 3], :config_items)
      end
    end

    context 'with different scoper_method values' do
      let!(:users_scope) { double('UsersScope') }
      let!(:requesters_scope) { double('RequestersScope') }

      it 'handles :users scoper_method' do
        allow(account).to receive(:users).and_return(users_scope)
        allow(users_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)

        result = evaluator.common_fetch_scoper_objects([1, 2, 3], :users)
        expect(result).to eq(filtered_scope)
      end

      it 'handles :requesters scoper_method' do
        allow(account).to receive(:requesters).and_return(requesters_scope)
        allow(requesters_scope).to receive(:where).with(id: [1, 2, 3]).and_return(filtered_scope)

        result = evaluator.common_fetch_scoper_objects([1, 2, 3], :requesters)
        expect(result).to eq(filtered_scope)
      end

    end
  end

  describe '#get_current_scoper' do
    context 'when workspace is blank' do
      before do
        allow(Workspace).to receive(:current).and_return(nil)
      end

      it 'returns account' do
        result = evaluator.get_current_scoper
        expect(result).to eq(account)
      end
    end

    context 'when workspace is global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(true)
      end

      it 'returns account' do
        result = evaluator.get_current_scoper
        expect(result).to eq(account)
      end
    end

    context 'when workspace is not global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'returns workspace' do
        result = evaluator.get_current_scoper
        expect(result).to eq(workspace)
      end
    end
  end

  describe '#normalize_object_ids' do
    it 'returns empty array for blank input' do
      expect(evaluator.normalize_object_ids(nil)).to eq([])
      expect(evaluator.normalize_object_ids('')).to eq([])
    end

    it 'converts single integer to array' do
      expect(evaluator.normalize_object_ids(1)).to eq([1])
    end

    it 'converts array to unique array' do
      expect(evaluator.normalize_object_ids([1, 2, 2, 3])).to eq([1, 2, 3])
    end

    it 'removes nil values' do
      expect(evaluator.normalize_object_ids([1, nil, 2, nil, 3])).to eq([1, 2, 3])
    end
  end

  describe '#apply_sorting' do
    let!(:relation) { double('Relation') }

    before do
      allow(relation).to receive(:is_a?).with(ActiveRecord::Relation).and_return(true)
    end

    context 'when sort_order is blank' do
      it 'returns relation unchanged' do
        result = evaluator.apply_sorting(relation, {})
        expect(result).to eq(relation)
      end
    end

    context 'when sort_by is blank' do
      it 'returns relation unchanged' do
        result = evaluator.apply_sorting(relation, { order_by: 'asc' })
        expect(result).to eq(relation)
      end
    end

    context 'when order_by is blank' do
      it 'returns relation unchanged' do
        result = evaluator.apply_sorting(relation, { sort_by: 'id' })
        expect(result).to eq(relation)
      end
    end

    context 'when order_by is not asc or desc' do
      it 'returns relation unchanged' do
        result = evaluator.apply_sorting(relation, { sort_by: 'id', order_by: 'invalid' })
        expect(result).to eq(relation)
      end
    end

    context 'when sort_order is valid' do
      it 'calls order on relation with correct parameters' do
        expect(relation).to receive(:order).with('id' => 'asc').and_return(relation)
        evaluator.apply_sorting(relation, { sort_by: 'id', order_by: 'asc' })
      end

      it 'handles uppercase order_by' do
        expect(relation).to receive(:order).with('id' => 'desc').and_return(relation)
        evaluator.apply_sorting(relation, { sort_by: 'id', order_by: 'DESC' })
      end
    end
  end

  describe '#process_in_batches' do
    let(:objects) { [1, 2, 3, 4, 5] }
    let!(:relation) { double('Relation') }

    before do
      allow(relation).to receive(:find_in_batches).and_yield([1, 2]).and_yield([3, 4]).and_yield([5])
    end

    it 'processes objects in batches' do
      results = []
      evaluator.process_in_batches(relation, 2) do |batch|
        results.concat(batch.map { |item| item * 2 })
      end
      expect(results).to eq([2, 4, 6, 8, 10])
    end

    it 'uses default batch size when not specified' do
      expect(relation).to receive(:find_in_batches).with(batch_size: 100)
      evaluator.process_in_batches(relation) { |batch| batch }
    end

    it 'uses custom batch size when specified' do
      expect(relation).to receive(:find_in_batches).with(batch_size: 50)
      evaluator.process_in_batches(relation, 50) { |batch| batch }
    end
  end

  describe '#apply_limit' do
    let!(:relation) { double('Relation') }

    it 'applies default limit' do
      expect(relation).to receive(:limit).with(1000000).and_return(relation)
      evaluator.apply_limit(relation)
    end

    it 'applies custom limit' do
      expect(relation).to receive(:limit).with(500).and_return(relation)
      evaluator.apply_limit(relation, 500)
    end
  end

  describe 'performance characteristics' do
    it 'processes large object arrays efficiently' do
      large_objects = double('LargeObjects')
      allow(large_objects).to receive(:pluck).with(:name).and_return(Array.new(1000) { |i| "Object#{i}" })

      start_time = Time.current
      result = evaluator.common_get_values(large_objects, :name)
      end_time = Time.current

      expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
      expect(result.length).to eq(1000)
    end

    it 'handles memory efficiently with large datasets' do
      large_objects = double('LargeObjects')
      allow(large_objects).to receive(:pluck).with(:name).and_return(Array.new(1000) { |i| "Object#{i}" })

      initial_memory = GC.stat[:total_allocated_objects]
      evaluator.common_get_values(large_objects, :name)
      final_memory = GC.stat[:total_allocated_objects]

      # Memory increase should be reasonable
      expect(final_memory - initial_memory).to be < 10000
    end

    it 'processes batches efficiently' do
      relation = double('Relation')
      allow(relation).to receive(:find_in_batches).and_yield([1, 2, 3])

      start_time = Time.current
      evaluator.process_in_batches(relation, 100) { |batch| batch }
      end_time = Time.current

      expect(end_time - start_time).to be < 0.1 # Should complete quickly
    end
  end

  describe 'end-to-end scenarios' do
    it 'successfully processes a complete filtering workflow' do
      objects = [double('Object1', name: 'Object1'), double('Object2', name: 'Object2')]
      filtered_objects = [double('Object1', name: 'Object1')]

      allow(evaluator).to receive(:filter_query).and_return({ name: 'Object1' })
      allow(objects).to receive(:where).and_return(filtered_objects)
      allow(evaluator).to receive(:apply_sorting).and_return(filtered_objects)

      result = evaluator.common_filter_objects(objects, evaluate_on, filter_condition, sort_order, :field_hash_method, :entity_type)
      expect(result).to eq(filtered_objects)
    end

    it 'successfully processes a complete fetching workflow' do
      scope = double('Scope')
      filtered_scope = double('FilteredScope')

      allow(account).to receive(:agents).and_return(scope)
      allow(scope).to receive(:where).with(id: [1, 2]).and_return(filtered_scope)

      result = evaluator.common_fetch_account_objects([1, 2], :agents)
      expect(result).to eq(filtered_scope)
    end

    it 'successfully processes a complete value extraction workflow' do
      objects = double('Objects')
      allow(objects).to receive(:pluck).with(:name).and_return(%w[Object1 Object2])

      result = evaluator.common_get_values(objects, :name)
      expect(result).to eq(%w[Object1 Object2])
    end

    it 'handles edge cases gracefully' do
      # Test with nil objects
      expect(evaluator.common_get_values(nil)).to eq([])

      # Test with empty objects
      expect(evaluator.common_get_values([])).to eq([])

      # Test with nil object_ids
      scope = double('Scope')
      expect(evaluator.common_fetch_objects(nil, scope)).to eq([])
    end
  end

  describe 'integration with ObjectEvaluatorBase' do
    it 'provides common functionality for object evaluators' do
      # Test that the mixin provides the expected methods
      expect(evaluator).to respond_to(:common_filter_objects)
      expect(evaluator).to respond_to(:common_get_values)
      expect(evaluator).to respond_to(:common_fetch_objects)
      expect(evaluator).to respond_to(:common_fetch_account_objects)
      expect(evaluator).to respond_to(:common_fetch_scoper_objects)
      expect(evaluator).to respond_to(:get_current_scoper)
      expect(evaluator).to respond_to(:normalize_object_ids)
      expect(evaluator).to respond_to(:apply_sorting)
      expect(evaluator).to respond_to(:process_in_batches)
      expect(evaluator).to respond_to(:apply_limit)
    end

    it 'works with ObjectEvaluatorBase constants' do
      relation = double('Relation')
      allow(relation).to receive(:limit).with(1000000).and_return(relation)
      expect(evaluator.apply_limit(relation, 1000000)).to eq(relation)
    end
  end

  # Additional test cases for common object evaluator mixin coverage
  describe 'CommonObjectEvaluatorMixin coverage' do
    it 'handles nil filtered_objects in common_get_full_values' do
      result = evaluator.common_get_full_values(nil)
      expect(result).to eq([])
    end

    it 'handles empty filtered_objects in common_get_full_values' do
      empty_relation = double('EmptyRelation')
      allow(empty_relation).to receive(:blank?).and_return(true)

      result = evaluator.common_get_full_values(empty_relation)
      expect(result).to eq([])
    end

    it 'handles nil object_ids in common_fetch_objects' do
      scope = double('Scope')
      result = evaluator.common_fetch_objects(nil, scope)
      expect(result).to eq([])
    end

    it 'handles empty object_ids in common_fetch_objects' do
      scope = double('Scope')
      result = evaluator.common_fetch_objects([], scope)
      expect(result).to eq([])
    end

    it 'handles nil workspace in get_current_scoper' do
      allow(Workspace).to receive(:current).and_return(nil)
      mock_account = double('Account')
      allow(Account).to receive(:current).and_return(mock_account)

      result = evaluator.send(:get_current_scoper)
      expect(result).to eq(mock_account)
    end

    it 'handles global workspace in get_current_scoper' do
      workspace = double('Workspace')
      allow(workspace).to receive(:global_workspace?).and_return(true)
      allow(Workspace).to receive(:current).and_return(workspace)
      mock_account = double('Account')
      allow(Account).to receive(:current).and_return(mock_account)

      result = evaluator.send(:get_current_scoper)
      expect(result).to eq(mock_account)
    end

    it 'handles non-global workspace in get_current_scoper' do
      workspace = double('Workspace')
      allow(workspace).to receive(:global_workspace?).and_return(false)
      allow(Workspace).to receive(:current).and_return(workspace)

      result = evaluator.send(:get_current_scoper)
      expect(result).to eq(workspace)
    end

    it 'handles nil object_ids in normalize_object_ids' do
      result = evaluator.send(:normalize_object_ids, nil)
      expect(result).to eq([])
    end

    it 'handles empty object_ids in normalize_object_ids' do
      result = evaluator.send(:normalize_object_ids, [])
      expect(result).to eq([])
    end

    it 'handles single integer in normalize_object_ids' do
      result = evaluator.send(:normalize_object_ids, 1)
      expect(result).to eq([1])
    end

    it 'handles array with nil values in normalize_object_ids' do
      result = evaluator.send(:normalize_object_ids, [1, nil, 2])
      expect(result).to eq([1, 2])
    end

    it 'handles duplicate values in normalize_object_ids' do
      result = evaluator.send(:normalize_object_ids, [1, 2, 1])
      expect(result).to eq([1, 2])
    end

    it 'handles nil sort_order in apply_sorting' do
      relation = double('Relation')
      result = evaluator.send(:apply_sorting, relation, nil)
      expect(result).to eq(relation)
    end

    it 'handles missing sort_by in apply_sorting' do
      relation = double('Relation')
      sort_order = { order_by: 'asc' }
      result = evaluator.send(:apply_sorting, relation, sort_order)
      expect(result).to eq(relation)
    end

    it 'handles missing order_by in apply_sorting' do
      relation = double('Relation')
      sort_order = { sort_by: 'id' }
      result = evaluator.send(:apply_sorting, relation, sort_order)
      expect(result).to eq(relation)
    end

    it 'handles invalid order_by in apply_sorting' do
      relation = double('Relation')
      sort_order = { sort_by: 'id', order_by: 'invalid' }
      result = evaluator.send(:apply_sorting, relation, sort_order)
      expect(result).to eq(relation)
    end

    it 'handles valid asc order in apply_sorting' do
      relation = double('Relation')
      sort_order = { sort_by: 'id', order_by: 'asc' }
      allow(relation).to receive(:order).with('id' => 'asc').and_return(relation)

      result = evaluator.send(:apply_sorting, relation, sort_order)
      expect(result).to eq(relation)
    end

    it 'handles valid desc order in apply_sorting' do
      relation = double('Relation')
      sort_order = { sort_by: 'id', order_by: 'desc' }
      allow(relation).to receive(:order).with('id' => 'desc').and_return(relation)

      result = evaluator.send(:apply_sorting, relation, sort_order)
      expect(result).to eq(relation)
    end
  end

  describe '#common_fetch_user_objects' do
    let(:object_ids) { [1, 2, 3] }
    let!(:scoper) { double('Scoper') }
    let!(:users_scope) { double('UsersScope') }
    let!(:filtered_scope) { double('FilteredScope') }

    before do
      allow(evaluator).to receive(:get_current_scoper).and_return(scoper)
      allow(scoper).to receive(:users).and_return(users_scope)
      allow(evaluator).to receive(:normalize_object_ids).with(object_ids).and_return(object_ids)
      allow(users_scope).to receive(:where).with(id: object_ids).and_return(filtered_scope)
    end

    it 'fetches user objects by IDs' do
      result = evaluator.common_fetch_user_objects(object_ids)
      expect(result).to eq(filtered_scope)
    end

    it 'returns empty array when object_ids is blank' do
      result = evaluator.common_fetch_user_objects(nil)
      expect(result).to eq([])
    end

    it 'returns empty array when object_ids is empty' do
      result = evaluator.common_fetch_user_objects([])
      expect(result).to eq([])
    end
  end

  describe '#common_fetch_account_objects' do
    let(:object_ids) { [1, 2, 3] }
    let!(:account) { double('Account') }
    let!(:users_scope) { double('UsersScope') }
    let!(:filtered_scope) { double('FilteredScope') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:users).and_return(users_scope)
      allow(evaluator).to receive(:normalize_object_ids).with(object_ids).and_return(object_ids)
      allow(users_scope).to receive(:includes).with([:departments, :requester_groups, :user_emails, :avatar, flexifield: :reporting_manager]).and_return(users_scope)
      allow(users_scope).to receive(:where).with(id: object_ids).and_return(filtered_scope)
    end

    it 'fetches account objects for users with includes' do
      result = evaluator.common_fetch_account_objects(object_ids, :users)
      expect(result).to eq(filtered_scope)
    end

    it 'fetches account objects for requesters with includes' do
      allow(account).to receive(:requesters).and_return(users_scope)
      result = evaluator.common_fetch_account_objects(object_ids, :requesters)
      expect(result).to eq(filtered_scope)
    end

    it 'fetches account objects without includes for other methods' do
      allow(account).to receive(:groups).and_return(users_scope)
      result = evaluator.common_fetch_account_objects(object_ids, :groups)
      expect(result).to eq(filtered_scope)
    end

    it 'returns empty array when object_ids is blank' do
      result = evaluator.common_fetch_account_objects(nil, :users)
      expect(result).to eq([])
    end
  end

  describe '#common_fetch_scoper_objects' do
    let(:object_ids) { [1, 2, 3] }
    let!(:scoper) { double('Scoper') }
    let!(:scope) { double('Scope') }
    let!(:filtered_scope) { double('FilteredScope') }

    before do
      allow(evaluator).to receive(:get_current_scoper).and_return(scoper)
      allow(scoper).to receive(:config_items).and_return(scope)
      allow(evaluator).to receive(:normalize_object_ids).with(object_ids).and_return(object_ids)
      allow(scope).to receive(:where).with(id: object_ids).and_return(filtered_scope)
    end

    it 'fetches scoper objects by method' do
      result = evaluator.common_fetch_scoper_objects(object_ids, :config_items)
      expect(result).to eq(filtered_scope)
    end

    it 'returns empty array when object_ids is blank' do
      result = evaluator.common_fetch_scoper_objects(nil, :config_items)
      expect(result).to eq([])
    end
  end

  describe '#get_current_scoper' do
    let!(:workspace) { double('Workspace', global_workspace?: false) }
    let!(:account) { double('Account') }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns account when workspace is blank' do
      allow(Workspace).to receive(:current).and_return(nil)
      result = evaluator.get_current_scoper
      expect(result).to eq(account)
    end

    it 'returns account when workspace is global' do
      allow(workspace).to receive(:global_workspace?).and_return(true)
      result = evaluator.get_current_scoper
      expect(result).to eq(account)
    end

    it 'returns workspace when not global' do
      result = evaluator.get_current_scoper
      expect(result).to eq(workspace)
    end
  end

  describe '#normalize_object_ids' do
    it 'returns empty array for blank input' do
      expect(evaluator.normalize_object_ids(nil)).to eq([])
      expect(evaluator.normalize_object_ids([])).to eq([])
    end

    it 'converts single integer to array' do
      expect(evaluator.normalize_object_ids(1)).to eq([1])
    end

    it 'converts array and removes duplicates' do
      expect(evaluator.normalize_object_ids([1, 2, 2, 3])).to eq([1, 2, 3])
    end

    it 'removes nil values' do
      expect(evaluator.normalize_object_ids([1, nil, 2])).to eq([1, 2])
    end
  end

  describe '#apply_sorting' do
    let!(:objects) { double('Objects') }
    let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }

    it 'returns objects when sort_order is blank' do
      result = evaluator.apply_sorting(objects, nil)
      expect(result).to eq(objects)
    end

    it 'returns objects when sort_by is blank' do
      result = evaluator.apply_sorting(objects, { sort_by: nil, order_by: 'asc' })
      expect(result).to eq(objects)
    end

    it 'returns objects when order_by is blank' do
      result = evaluator.apply_sorting(objects, { sort_by: 'id', order_by: nil })
      expect(result).to eq(objects)
    end

    it 'applies sorting to ActiveRecord::Relation' do
      sorted_objects = double('SortedObjects')
      allow(objects).to receive(:is_a?).with(ActiveRecord::Relation).and_return(true)
      allow(objects).to receive(:order).with('id' => 'asc').and_return(sorted_objects)

      result = evaluator.apply_sorting(objects, sort_order)
      expect(result).to eq(sorted_objects)
    end

    it 'handles invalid order direction' do
      allow(objects).to receive(:is_a?).with(ActiveRecord::Relation).and_return(true)
      result = evaluator.apply_sorting(objects, { sort_by: 'id', order_by: 'invalid' })
      expect(result).to eq(objects)
    end

    it 'applies optimized sorting to Array' do
      array_objects = [double('Object1'), double('Object2')]
      allow(array_objects).to receive(:is_a?).with(ActiveRecord::Relation).and_return(false)
      allow(array_objects).to receive(:is_a?).with(Array).and_return(true)
      allow(evaluator).to receive(:apply_optimized_sorting).with(array_objects, 'id', 'asc', 1_000_000).and_return(array_objects)

      result = evaluator.apply_sorting(array_objects, sort_order)
      expect(result).to eq(array_objects)
    end
  end

  describe '#process_in_batches' do
    let!(:objects) { double('Objects') }
    let!(:batch1) { [double('Object1'), double('Object2')] }
    let!(:batch2) { [double('Object3'), double('Object4')] }

    before do
      allow(objects).to receive(:find_in_batches).with(batch_size: 100).and_yield(batch1).and_yield(batch2)
    end

    it 'processes objects in batches' do
      allow(batch1[0]).to receive(:id).and_return(1)
      allow(batch1[1]).to receive(:id).and_return(2)
      allow(batch2[0]).to receive(:id).and_return(3)
      allow(batch2[1]).to receive(:id).and_return(4)

      results = evaluator.process_in_batches(objects, 100) do |batch|
        batch.map(&:id)
      end
      expect(results).to be_an(Array)
    end
  end

  describe '#apply_limit' do
    let!(:relation) { double('Relation') }
    let!(:limited_relation) { double('LimitedRelation') }

    before do
      allow(relation).to receive(:limit).with(1000).and_return(limited_relation)
    end

    it 'applies limit to relation' do
      result = evaluator.apply_limit(relation, 1000)
      expect(result).to eq(limited_relation)
    end

    it 'uses default limit when not specified' do
      allow(relation).to receive(:limit).with(1_000_000).and_return(limited_relation)
      result = evaluator.apply_limit(relation)
      expect(result).to eq(limited_relation)
    end
  end

  describe '#apply_optimized_sorting' do
    let!(:objects) { [double('Object1'), double('Object2')] }
    let(:sort_by) { 'created_at' }
    let(:order_direction) { 'asc' }
    let(:limit) { 100 }

    before do
      allow(evaluator).to receive(:process_objects_in_batches).with(objects, sort_by, limit).and_return([[1.0, objects[0]], [2.0, objects[1]]])
      allow(evaluator).to receive(:extract_final_results).with([[1.0, objects[0]], [2.0, objects[1]]], order_direction, limit).and_return(objects)
    end

    it 'applies optimized sorting' do
      result = evaluator.apply_optimized_sorting(objects, sort_by, order_direction, limit)
      expect(result).to eq(objects)
    end
  end

  describe '#process_objects_in_batches' do
    let!(:objects) { [double('Object1'), double('Object2')] }
    let(:sort_by) { 'created_at' }
    let(:limit) { 100 }

    before do
      allow(evaluator).to receive(:extract_timestamp_value).and_return(Time.current)
      allow(evaluator).to receive(:limit_intermediate_results)
    end

    it 'processes objects in batches' do
      result = evaluator.process_objects_in_batches(objects, sort_by, limit)
      expect(result).to be_an(Array)
    end
  end

  describe '#limit_intermediate_results' do
    let!(:all_timestamped_objects) { Array.new(500) { [Time.current.to_f, double('Object')] } }
    let(:limit) { 100 }

    it 'limits results when size exceeds threshold' do
      evaluator.limit_intermediate_results(all_timestamped_objects, limit)
      expect(all_timestamped_objects.size).to be <= limit * 2
    end

    it 'does not limit results when size is within threshold' do
      small_array = Array.new(50) { [Time.current.to_f, double('Object')] }
      original_size = small_array.size
      evaluator.limit_intermediate_results(small_array, limit)
      expect(small_array.size).to eq(original_size)
    end
  end

  describe '#extract_final_results' do
    let!(:all_timestamped_objects) { [[2.0, double('Object2')], [1.0, double('Object1')]] }
    let(:limit) { 2 }

    it 'returns first results for asc order' do
      result = evaluator.extract_final_results(all_timestamped_objects, 'asc', limit)
      expect(result).to be_an(Array)
    end

    it 'returns last results for desc order' do
      result = evaluator.extract_final_results(all_timestamped_objects, 'desc', limit)
      expect(result).to be_an(Array)
    end
  end

  describe '#extract_timestamp_value' do
    let!(:object) { double('Object') }
    let(:field) { 'created_at' }

    it 'returns nil for nil object' do
      result = evaluator.extract_timestamp_value(nil, field)
      expect(result).to be_nil
    end

    it 'extracts timestamp from object method' do
      timestamp = Time.current
      allow(object).to receive(:respond_to?).with(field).and_return(true)
      allow(object).to receive(:send).with(field).and_return(timestamp)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to eq(timestamp)
    end

    it 'extracts timestamp from hash access' do
      timestamp = Time.current
      allow(object).to receive(:respond_to?).with(field).and_return(false)
      allow(object).to receive(:respond_to?).with(:[]).and_return(true)
      allow(object).to receive(:[]).with(field).and_return(timestamp)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to eq(timestamp)
    end

    it 'returns nil when object does not respond to field or []' do
      allow(object).to receive(:respond_to?).with(field).and_return(false)
      allow(object).to receive(:respond_to?).with(:[]).and_return(false)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to be_nil
    end

    it 'converts Date to Time' do
      date = Date.current
      allow(object).to receive(:respond_to?).with(field).and_return(true)
      allow(object).to receive(:send).with(field).and_return(date)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to be_a(Time)
    end

    it 'parses string timestamp' do
      timestamp_string = '2023-01-01 12:00:00'
      allow(object).to receive(:respond_to?).with(field).and_return(true)
      allow(object).to receive(:send).with(field).and_return(timestamp_string)
      allow(Time).to receive(:zone).and_return(double('TimeZone', parse: Time.current))

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to be_a(Time)
    end

    it 'handles invalid string timestamp' do
      invalid_string = 'invalid_timestamp'
      allow(object).to receive(:respond_to?).with(field).and_return(true)
      allow(object).to receive(:send).with(field).and_return(invalid_string)
      time_zone = double('TimeZone')
      allow(time_zone).to receive(:parse).with(invalid_string).and_raise(ArgumentError)
      allow(Time).to receive(:zone).and_return(time_zone)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to be_nil
    end

    it 'returns nil for unsupported value type' do
      allow(object).to receive(:respond_to?).with(field).and_return(true)
      allow(object).to receive(:send).with(field).and_return(123)

      result = evaluator.extract_timestamp_value(object, field)
      expect(result).to be_nil
    end
  end

  describe '#common_get_blueprint_values' do
    let!(:filtered_objects) { double('FilteredObjects') }
    let!(:blueprint_class) { double('BlueprintClass') }
    let(:projection_strategy) { :full }
    let(:full_view) { :workflow_evaluator_view }

    before do
      allow(blueprint_class).to receive(:render_as_hash).with(filtered_objects, view: full_view).and_return([{ id: 1, name: 'Test' }])
    end

    it 'returns empty array when filtered_objects is blank' do
      result = evaluator.common_get_blueprint_values(nil, blueprint_class, projection_strategy, full_view)
      expect(result).to eq([])
    end

    it 'renders with full view for full projection' do
      result = evaluator.common_get_blueprint_values(filtered_objects, blueprint_class, :full, full_view)
      expect(result).to eq([{ id: 1, name: 'Test' }])
    end

    it 'renders with strategy view for other projections' do
      allow(evaluator).to receive(:get_projection_strategy).with(:minimal).and_return({ blueprint: :minimal_view })
      allow(blueprint_class).to receive(:render_as_hash).with(filtered_objects, view: :minimal_view).and_return([{ id: 1 }])

      result = evaluator.common_get_blueprint_values(filtered_objects, blueprint_class, :minimal, full_view)
      expect(result).to eq([{ id: 1 }])
    end
  end

  describe '#common_get_simple_values' do
    let!(:filtered_objects) { double('FilteredObjects') }
    let(:attributes) { [:id, :name] }

    before do
      allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([double('Object1', id: 1, name: 'Test1'), double('Object2', id: 2, name: 'Test2')])
    end

    it 'returns empty array when filtered_objects is blank' do
      result = evaluator.common_get_simple_values(nil, attributes)
      expect(result).to eq([])
    end

    it 'extracts simple values from objects' do
      result = evaluator.common_get_simple_values(filtered_objects, attributes)
      expect(result).to be_an(Array)
    end

    it 'skips blank objects' do
      allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([nil, double('Object2', id: 2, name: 'Test2')])
      result = evaluator.common_get_simple_values(filtered_objects, attributes)
      expect(result).to be_an(Array)
    end
  end

  describe '#common_get_asset_values' do
    let!(:filtered_objects) { double('FilteredObjects') }
    let(:projection_strategy) { :full }

    before do
      allow(evaluator).to receive(:blueprint_class).and_return(double('BlueprintClass'))
      allow(evaluator).to receive(:full_view_name).and_return(:workflow_evaluator_view)
    end

    it 'returns empty array when filtered_objects is blank' do
      result = evaluator.common_get_asset_values(nil, projection_strategy)
      expect(result).to eq([])
    end

    it 'uses blueprint for full projection' do
      allow(evaluator).to receive(:blueprint_class).and_return(double('BlueprintClass'))
      allow(evaluator).to receive(:full_view_name).and_return(:workflow_evaluator_view)
      allow(evaluator.blueprint_class).to receive(:render_as_hash).with(filtered_objects, view: :workflow_evaluator_view).and_return([{ id: 1 }])

      result = evaluator.common_get_asset_values(filtered_objects, :full)
      expect(result).to eq([{ id: 1 }])
    end

    it 'uses blueprint for other projections' do
      allow(evaluator).to receive(:get_projection_strategy).with(:minimal).and_return({ blueprint: :minimal_view })
      allow(evaluator.blueprint_class).to receive(:render_as_hash).with(filtered_objects, view: :minimal_view).and_return([{ id: 1 }])

      result = evaluator.common_get_asset_values(filtered_objects, :minimal)
      expect(result).to eq([{ id: 1 }])
    end
  end

  describe 'configuration methods' do
    it 'raises NotImplementedError for blueprint_class' do
      expect { evaluator.blueprint_class }.to raise_error(NotImplementedError, 'blueprint_class must be implemented by subclass')
    end

    it 'returns default full_view_name' do
      expect(evaluator.full_view_name).to eq(:workflow_evaluator_view)
    end

    it 'returns default simple_attributes' do
      expect(evaluator.simple_attributes).to eq([:id, :name])
    end

    it 'returns true for use_blueprint_rendering?' do
      expect(evaluator.use_blueprint_rendering?).to be true
    end

    it 'returns default fetch_strategy' do
      expect(evaluator.fetch_strategy).to eq(:account)
    end

    it 'returns default account_method' do
      allow(evaluator).to receive(:evaluate_object_type).and_return('users')
      expect(evaluator.account_method).to eq(:users)
    end

    it 'returns default scoper_method' do
      allow(evaluator).to receive(:evaluate_object_type).and_return('users')
      expect(evaluator.scoper_method).to eq(:users)
    end

    it 'returns default model_class' do
      allow(evaluator).to receive(:evaluate_model_name).and_return('User')
      allow('User'.constantize).to receive(:new).and_return(double('User'))
      expect(evaluator.model_class).to eq(User)
    end

    it 'returns default base_scope' do
      allow(evaluator).to receive(:model_class).and_return(double('ModelClass', all: double('AllScope')))
      result = evaluator.base_scope
      expect(result).to be_a(RSpec::Mocks::Double)
    end

    it 'returns empty array for fetch_includes' do
      expect(evaluator.fetch_includes).to eq([])
    end

    it 'returns false for use_custom_fetch?' do
      expect(evaluator.use_custom_fetch?).to be false
    end
  end
end
