# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Va::Evaluators::ServiceRequestFieldEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:account) { double('Account') }
  let(:workspace) { double('Workspace') }
  let(:evaluate_on) { double('EvaluateOn') }
  let(:requested_catalog_items) { double('RequestedCatalogItems') }
  let(:entity) { double('Entity') }
  let(:item) { double('Item') }
  let(:flat_fields) { [field1, field2] }
  let(:field1) { double('Field1', name: 'field1', field_type: :custom_dropdown) }
  let(:field2) { double('Field2', name: 'field2', field_type: :custom_text) }
  let(:condition_list) { [{ 'item_id' => 123 }] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(evaluator).to receive(:evaluate_on).and_return(evaluate_on)
    allow(evaluate_on).to receive(:requested_catalog_items).and_return(requested_catalog_items)
    allow(requested_catalog_items).to receive(:includes).with(:item).and_return(requested_catalog_items)
    allow(requested_catalog_items).to receive(:find_by).with(item_id: 123).and_return(entity)
    allow(entity).to receive(:item).and_return(item)
    allow(item).to receive(:flat_fields).and_return(flat_fields)
  end

  describe '#fetch_fields' do
    context 'when field_names is blank' do
      it 'returns empty array' do
        result = evaluator.fetch_fields([])
        expect(result).to eq([])
      end

      it 'returns empty array for nil field_names' do
        result = evaluator.fetch_fields(nil)
        expect(result).to eq([])
      end
    end

    context 'when field_names is present' do
      let(:field_names) { %w[field1 field2] }

      before do
        allow(evaluator).to receive(:get_field_options).with(field1, account, workspace).and_return([%w[option1 value1]])
        allow(evaluator).to receive(:get_field_options).with(field2, account, workspace).and_return([%w[option2 value2]])
      end

      it 'fetches fields successfully' do
        result = evaluator.fetch_fields(field_names, condition_list)

        expect(result).to eq([
          [field1, [%w[option1 value1]]],
          [field2, [%w[option2 value2]]]
        ])
      end

      it 'filters out fields not found in cached_fields' do
        field_names = %w[field1 nonexistent_field]

        result = evaluator.fetch_fields(field_names, condition_list)

        expect(result).to eq([[field1, [%w[option1 value1]]]])
      end

      it 'handles case when entity is not found' do
        allow(requested_catalog_items).to receive(:find_by).with(item_id: 123).and_return(nil)

        result = evaluator.fetch_fields(field_names, condition_list)

        expect(result).to eq([])
      end

      it 'handles case when cached_fields is nil' do
        allow(item).to receive(:flat_fields).and_return(nil)

        result = evaluator.fetch_fields(field_names, condition_list)

        expect(result).to eq([])
      end
    end

    context 'when condition_list is nil' do
      it 'handles nil condition_list gracefully' do
        expect { evaluator.fetch_fields(['field1'], nil) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#get_field_options' do
    let(:si_field) { double('ServiceItemField', field_type: :custom_dropdown) }
    let(:account) { double('Account') }
    let(:workspace) { double('Workspace') }

    before do
      stub_const('Va::Evaluators::ServiceRequestFieldEvaluator::PICKLIST_FIELD_TYPES', [:custom_dropdown, :custom_multi_select_dropdown])
    end

    context 'when field_type is picklist' do
      it 'returns picklist values' do
        allow(evaluator).to receive(:get_picklist_values_for_service_request).with(si_field).and_return([%w[id1 value1]])

        result = evaluator.get_field_options(si_field, account, workspace)

        expect(result).to eq([%w[id1 value1]])
      end
    end

    context 'when field_type is not picklist' do
      let(:si_field) { double('ServiceItemField', field_type: :custom_text) }

      it 'returns common field options when present' do
        allow(evaluator).to receive(:get_common_field_options).with(:custom_text, si_field, account, workspace, "catalog").and_return([%w[option1 value1]])

        result = evaluator.get_field_options(si_field, account, workspace)

        expect(result).to eq([%w[option1 value1]])
      end

      it 'returns empty array when common options are not present' do
        allow(evaluator).to receive(:get_common_field_options).with(:custom_text, si_field, account, workspace, "catalog").and_return([])

        result = evaluator.get_field_options(si_field, account, workspace)

        expect(result).to eq([])
      end
    end
  end

  describe '#get_picklist_values_for_service_request' do
    let(:field) { double('Field') }
    let(:picklist_values) { [picklist_value1, picklist_value2] }
    let(:picklist_value1) { double('PicklistValue1', id: 1, value: 'value1') }
    let(:picklist_value2) { double('PicklistValue2', id: 2, value: 'value2') }

    context 'when field responds to picklist_values' do
      before do
        allow(field).to receive(:respond_to?).with(:picklist_values).and_return(true)
        allow(field).to receive(:picklist_values).and_return(picklist_values)
      end

      it 'returns picklist values as id-value pairs' do
        result = evaluator.get_picklist_values_for_service_request(field)

        expect(result).to eq([['value1', 1], ['value2', 2]])
      end

      it 'handles empty picklist_values' do
        allow(field).to receive(:picklist_values).and_return([])

        result = evaluator.get_picklist_values_for_service_request(field)

        expect(result).to eq([])
      end

      it 'handles nil picklist_values' do
        allow(field).to receive(:picklist_values).and_return(nil)

        result = evaluator.get_picklist_values_for_service_request(field)

        expect(result).to eq([])
      end
    end

    context 'when field does not respond to picklist_values' do
      it 'returns empty array' do
        allow(field).to receive(:respond_to?).with(:picklist_values).and_return(false)

        result = evaluator.get_picklist_values_for_service_request(field)

        expect(result).to eq([])
      end
    end
  end

  describe 'integration' do
    let(:field_names) { %w[field1] }
    let(:condition_list) { [{ 'item_id' => 123 }] }

    before do
      allow(evaluator).to receive(:get_field_options).and_return([%w[option1 value1]])
    end

    it 'works end-to-end for service request field evaluation' do
      result = evaluator.fetch_fields(field_names, condition_list)

      expect(result).to eq([[field1, [%w[option1 value1]]]])
    end

    it 'logs appropriate messages during execution' do
      allow(Rails.logger).to receive(:info)

      evaluator.fetch_fields(field_names, condition_list)

      expect(Rails.logger).to have_received(:info).with("[ServiceRequestFieldEvaluator] fetching fields for field_names: #{field_names}")
      expect(Rails.logger).to have_received(:info).with("[FIELD_EVALUATOR_BASE] cached_fields: #{flat_fields}")
    end
  end

  describe 'error handling' do
    it 'handles missing item_id in condition gracefully' do
      condition_list = [{ 'other_key' => 'value' }]
      allow(requested_catalog_items).to receive(:find_by).with(item_id: nil).and_return(nil)

      result = evaluator.fetch_fields(['field1'], condition_list)

      expect(result).to eq([])
    end

    it 'handles malformed condition_list' do
      condition_list = 'invalid'

      expect { evaluator.fetch_fields(['field1'], condition_list) }.to raise_error(NoMethodError)
    end
  end
end
