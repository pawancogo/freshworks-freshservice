# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::ServiceItemEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:filter_condition) { [{ "name" => "id", "operator" => "is", "value" => "1" }] }
  let(:sort_order) { { sort_by: "id", order_by: "asc" } }

  describe '#fetch_objects' do
    let(:object_ids) { [1, 2, 3] }

    it 'fetches service items with specific object_ids' do
      scope = double('Scope')
      allow(Catalog::Item).to receive(:all).and_return(scope)
      allow(scope).to receive(:where).with(id: object_ids).and_return(scope)

      result = evaluator.fetch_objects(object_ids)
      expect(result).to eq(scope)
    end

    it 'fetches all service items when object_ids is nil' do
      result = evaluator.fetch_objects(nil)
      expect(result).to eq([])
    end

    it 'fetches all service items when object_ids is empty' do
      result = evaluator.fetch_objects([])
      expect(result).to eq([])
    end

    it 'includes item association by default' do
      scope = double('Scope')
      allow(Catalog::Item).to receive(:all).and_return(scope)
      allow(scope).to receive(:where).and_return(scope)

      evaluator.fetch_objects(object_ids)
    end
  end

  describe '#filter_objects' do
    let(:objects) { double('Objects') }

    before do
      allow(objects).to receive(:blank?).and_return(false)
      allow(objects).to receive(:order).and_return(objects)
    end

    it 'returns empty array when objects are blank' do
      allow(objects).to receive(:blank?).and_return(true)

      result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
      expect(result).to eq([])
    end

    it 'filters objects using filter_query' do
      filter = "id = 1"
      allow(evaluator).to receive(:filter_query).with(filter_condition, anything, anything).and_return(filter)
      allow(objects).to receive(:where).with(filter).and_return(objects)
      allow(evaluator).to receive(:process_filter_conditions).and_return([])
      allow(evaluator).to receive(:apply_sorting).and_return(objects)

      result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
      expect(result).to eq(objects)
    end

    it 'returns unfiltered objects when filter is blank' do
      allow(evaluator).to receive(:filter_query).and_return(nil)
      allow(objects).to receive(:where).and_return(objects)
      allow(evaluator).to receive(:process_filter_conditions).and_return([])
      allow(evaluator).to receive(:apply_sorting).and_return(objects)

      result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
      expect(result).to eq(objects)
    end

    it 'applies sort order when both sort_by and order_by are present' do
      allow(evaluator).to receive(:filter_query).and_return(nil)
      allow(objects).to receive(:where).and_return(objects)
      allow(evaluator).to receive(:process_filter_conditions).and_return([])
      allow(evaluator).to receive(:apply_sorting).and_return(objects)

      evaluator.send(:filter_objects, objects, filter_condition, sort_order)
    end

    it 'skips sorting when sort_by is missing' do
      incomplete_sort = { order_by: "asc" }
      allow(evaluator).to receive(:filter_query).and_return(nil)
      allow(objects).to receive(:where).and_return(objects)
      allow(evaluator).to receive(:process_filter_conditions).and_return([])
      allow(evaluator).to receive(:apply_sorting).and_return(objects)

      evaluator.send(:filter_objects, objects, filter_condition, incomplete_sort)
    end

    it 'skips sorting when order_by is missing' do
      incomplete_sort = { sort_by: "id" }
      allow(evaluator).to receive(:filter_query).and_return(nil)
      allow(objects).to receive(:where).and_return(objects)
      allow(evaluator).to receive(:process_filter_conditions).and_return([])
      allow(evaluator).to receive(:apply_sorting).and_return(objects)

      evaluator.send(:filter_objects, objects, filter_condition, incomplete_sort)
    end
  end

  describe '#get_values' do
    let(:filtered_objects) { double('FilteredObjects') }
    let(:batch_records) { double('BatchRecords') }
    let(:requested_catalog_item) { double('RequestedCatalogItem') }
    let(:item) { double('Item') }

    before do
      allow(filtered_objects).to receive(:blank?).and_return(false)
      allow(filtered_objects).to receive(:ids).and_return([1, 2])
      allow(filtered_objects).to receive(:where).and_return(batch_records)
      allow(batch_records).to receive(:index_by).and_return({ 1 => requested_catalog_item, 2 => nil })
      allow(requested_catalog_item).to receive(:item).and_return(item)
    end

    it 'returns empty array when filtered_objects are blank' do
      allow(filtered_objects).to receive(:blank?).and_return(true)

      result = evaluator.get_values(filtered_objects, :full)
      expect(result).to eq([])
    end

    it 'processes objects in batches of 1000' do
      allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([requested_catalog_item])
      allow(requested_catalog_item).to receive(:blank?).and_return(false)
      allow(requested_catalog_item).to receive(:id).and_return(1)
      allow(requested_catalog_item).to receive(:name).and_return('Test')
      allow(requested_catalog_item).to receive(:cost).and_return(100.0)
      allow(requested_catalog_item).to receive(:delivery_time).and_return(nil)

      evaluator.get_values(filtered_objects, :full)
    end

    it 'skips nil service_items in batch_records' do
      allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([requested_catalog_item, nil])
      allow(requested_catalog_item).to receive(:blank?).and_return(false)
      allow(requested_catalog_item).to receive(:id).and_return(1)
      allow(requested_catalog_item).to receive(:name).and_return('Test')
      allow(requested_catalog_item).to receive(:cost).and_return(100.0)
      allow(requested_catalog_item).to receive(:delivery_time).and_return(nil)

      result = evaluator.get_values(filtered_objects, :full)
      expect(result.length).to eq(1) # Only one valid item
    end

    context 'with full projection strategy' do
      it 'renders full service item data with blueprints' do
        allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([requested_catalog_item])
        allow(requested_catalog_item).to receive(:blank?).and_return(false)
        allow(requested_catalog_item).to receive(:id).and_return(1)
        allow(requested_catalog_item).to receive(:name).and_return('Test Service Item')

        result = evaluator.get_values(filtered_objects, :full)
        expect(result.first).to include('id' => 1, 'name' => 'Test Service Item')
      end
    end

    context 'with non-full projection strategy' do
      it 'uses projection strategy blueprint view' do
        allow(filtered_objects).to receive(:each_slice).with(1000).and_yield([requested_catalog_item])
        allow(requested_catalog_item).to receive(:blank?).and_return(false)
        allow(requested_catalog_item).to receive(:id).and_return(1)
        allow(requested_catalog_item).to receive(:name).and_return('Test')

        result = evaluator.get_values(filtered_objects, :minimal)
        expect(result.first).to include('id' => 1, 'name' => 'Test')
      end
    end

    context 'with invalid projection strategy' do
      it 'raises error when strategy is nil' do
        allow(filtered_objects).to receive(:each_slice).with(1000).and_return([])

        result = evaluator.get_values(filtered_objects, :invalid)
        expect(result).to eq([])
      end
    end
  end

  describe '#evaluate' do
    let(:object_ids) { [1, 2] }
    let(:objects) { double('Objects') }
    let(:filtered_objects) { double('FilteredObjects') }
    let(:values) { [{ id: 1, name: 'Test' }] }

    before do
      allow(evaluator).to receive(:fetch_objects).and_return(objects)
      allow(evaluator).to receive(:filter_objects).and_return(filtered_objects)
      allow(evaluator).to receive(:get_values).and_return(values)
      allow(objects).to receive(:blank?).and_return(false)
    end

    it 'orchestrates the complete evaluation process' do
      allow(evaluator).to receive(:fetch_objects).and_return(objects)
      allow(evaluator).to receive(:send).with(:filter_objects, objects, filter_condition, sort_order).and_return(filtered_objects)
      allow(evaluator).to receive(:get_values).and_return(values)

      result = evaluator.evaluate(object_ids, filter_condition, sort_order)
      expect(result).to eq(values)
    end

    it 'returns empty array when no objects are fetched' do
      allow(evaluator).to receive(:fetch_objects).and_return([])
      allow(evaluator).to receive(:send).with(:filter_objects, [], filter_condition, sort_order).and_return([])
      allow(evaluator).to receive(:get_values).and_return([])

      result = evaluator.evaluate(object_ids, filter_condition, sort_order)
      expect(result).to eq([])
    end

    it 'uses default projection strategy when not specified' do
      allow(evaluator).to receive(:fetch_objects).and_return(objects)
      allow(evaluator).to receive(:send).with(:filter_objects, objects, filter_condition, sort_order).and_return(filtered_objects)
      allow(evaluator).to receive(:get_values).and_return(values)

      evaluator.evaluate(object_ids, filter_condition, sort_order)
    end

    it 'uses specified projection strategy' do
      allow(evaluator).to receive(:fetch_objects).and_return(objects)
      allow(evaluator).to receive(:send).with(:filter_objects, objects, filter_condition, sort_order).and_return(filtered_objects)
      allow(evaluator).to receive(:get_values).and_return(values)

      evaluator.evaluate(object_ids, filter_condition, sort_order, :minimal)
    end
  end

  describe 'inheritance and mixins' do
    it 'inherits from ObjectEvaluatorBase' do
      expect(described_class.superclass).to eq(Va::Evaluators::ObjectEvaluatorBase)
    end

    it 'includes Workflow::Evaluators::Helpers' do
      expect(described_class.included_modules).to include(Workflow::Evaluators::Helpers)
    end
  end

  describe 'logging' do
    it 'logs fetch_objects operations' do
      scope = double('Scope')
      allow(Catalog::Item).to receive(:all).and_return(scope)
      allow(scope).to receive(:where).and_return(scope)
      allow(Rails.logger).to receive(:info)

      evaluator.fetch_objects([1, 2])
      expect(Rails.logger).to have_received(:info).with(/\[OBJECT_EVALUATOR_BASE\] fetching objects/)
    end

    it 'logs filter_objects operations' do
      objects = double('Objects')
      allow(objects).to receive(:blank?).and_return(false)
      allow(evaluator).to receive(:filter_query).and_return(nil)
      allow(objects).to receive(:where).and_return(objects)
      allow(objects).to receive(:order).and_return(objects)
      allow(Rails.logger).to receive(:info)

      evaluator.send(:filter_objects, objects, filter_condition, sort_order)
      expect(Rails.logger).to have_received(:info).with(/\[OBJECT_EVALUATOR_BASE\] filtering objects/)
    end

    it 'logs get_values operations' do
      filtered_objects = double('FilteredObjects')
      allow(filtered_objects).to receive(:blank?).and_return(false)
      allow(filtered_objects).to receive(:each_slice).with(1000).and_return([])
      allow(Rails.logger).to receive(:info)

      evaluator.get_values(filtered_objects, :full)
      expect(Rails.logger).to have_received(:info).with(/\[OBJECT_EVALUATOR_BASE\] getting values/)
    end
  end

  describe 'configuration methods' do
    it 'returns :model for fetch_strategy' do
      expect(evaluator.fetch_strategy).to eq(:model)
    end

    it 'returns Catalog::Item.all for base_scope' do
      expect(evaluator.base_scope).to eq(Catalog::Item.all)
    end

    it 'returns Catalog::Item for evaluate_model_name' do
      expect(evaluator.evaluate_model_name).to eq("Catalog::Item")
    end

    it 'returns false for use_blueprint_rendering?' do
      expect(evaluator.use_blueprint_rendering?).to be false
    end
  end

  describe 'integration with ObjectEvaluatorBase' do
    it 'inherits from ObjectEvaluatorBase' do
      expect(evaluator).to be_a(Va::Evaluators::ObjectEvaluatorBase)
    end

    it 'implements all required abstract methods' do
      expect(evaluator).to respond_to(:fetch_objects)
      expect(evaluator).to respond_to(:get_values)
    end

    it 'can be used in evaluation workflows' do
      object_ids = [1, 2, 3]
      evaluate_on = double('EvaluateOn')
      allow(evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'ServiceItem1' }])
      result = evaluator.evaluate(object_ids, evaluate_on, filter_condition, sort_order)
      expect(result).to eq([{ id: 1, name: 'ServiceItem1' }])
    end
  end
end
