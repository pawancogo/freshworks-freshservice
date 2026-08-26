# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/product_helper.rb'

describe AuditLog::Transformers::Product do
  let(:klass) { AuditLog::Transformers::Product }
  let(:module_name) { I18n.t('js_translations.audit_logs.transformer.object_type.itil_product') }

  describe '#Product create case' do

  end

  describe '#product update case' do
    it 'humanizes the update of a product' do
      hypertrail_response = mock_product_hypertail_response_update
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a product' do
      hypertrail_response = mock_product_hypertail_response_update
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a product without manufacturer' do
      hypertrail_response = mock_product_hypertail_response_update
      hypertrail_response[:data][:content][:changes].delete(:manufacturer)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a product with empty changes' do
      hypertrail_response = mock_product_hypertail_response_update
      hypertrail_response[:data][:content].delete(:changes)
      transformed = klass.new(hypertrail_response[:data], {}).transform
      expect(transformed).to eq(nil)
    end

    it 'humanizes the update of a product with nil changes' do
    hypertrail_response = mock_product_hypertail_response_update
    hypertrail_response[:data][:content][:changes][:manufacturer] = nil
    transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
    expected_output = expected_output_product_update(module_name, hypertrail_response)
    expect(transformed).to eq(expected_output)
  end

    it 'humanizes the update of a Product with name as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:name, ['Hp', 'HP update'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with depreciation as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:depreciation_id, ['null', 3])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'should handle the invalid asset type value as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:ci_type_id, [2, 'test'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with manufacturer as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:manufacturer, ['Apple', 'Apple Updated'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with description as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:description, ['Test Description', 'Test Description Updated'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end
    it 'should handle the invalid depreciation_id as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:depreciation_id, [2, 'test'])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with category_id as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:category_id, [1, 2])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with asset type as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:ci_type_id, [1, 2])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the update of a Product with status as single field update' do
      hypertrail_response = mock_product_hypertrail_single_update_response(:status, [1, 2])
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_output_product_update(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#product destroy case' do
    it 'humanizes the destroy of a product' do
      hypertrail_response = mock_product_hypertail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.description.deletion', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name] )]]
      expect(transformed).to eq(expected_output)
    end
  end
end
