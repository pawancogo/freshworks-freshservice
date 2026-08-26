# frozen_string_literal: true

# spec/app/blueprints/va_rule_transformer_spec.rb
require 'spec_helper'

RSpec.describe VaRuleTransformer do
  let(:va_rule_transformer) { described_class.new }
  let(:result_hash) do
    { name: 'category', field_type: 'default_category', operator: 'is', value: 'Software', rule_type: 'nested_rule',
      nested_rules: [{ name: 'sub_category', value: 'MS Office' }, { name: 'item_category', value: '' }] }
  end
  let(:options) { {} }

  describe '#transform' do
    context 'when object is blank' do
      it 'returns the result_hash unchanged' do
        expect(va_rule_transformer.transform(result_hash, nil, options)).to eq(result_hash)
      end
    end

    context 'when object has a valid rule_type' do
      it 'calls the appropriate transformer and super' do
        object = double('Object', rule_type: 3)
        supervisor_transformer = class_double('SupervisorRuleTransformer').as_stubbed_const
        transformed_result = result_hash.clone
        transformed_result[:name] = 'category_transformed'
        transformed_result[:value] = 'software_transformed'
        allow(supervisor_transformer).to receive(:transform).and_return([transformed_result, {}])

        expect(va_rule_transformer.transform(result_hash, object, options)).to eq(transformed_result)
        expect(supervisor_transformer).to have_received(:transform).with(result_hash, object, options)
      end
    end

    context 'when object has an invalid rule_type' do
      it 'should return result hash as it is' do
        object = double('Object', rule_type: 777)
        expect(va_rule_transformer.transform(result_hash, object, options)).to eq(result_hash)
      end
    end

    context 'when dependency_hash is updated' do
      it 'updates the dependency_hash correctly' do
        object = double('Object', rule_type: 3)
        supervisor_transformer = class_double('SupervisorRuleTransformer').as_stubbed_const
        allow(supervisor_transformer).to receive(:transform).and_return([result_hash, { dependencies: [{ name: 'priority', value: '1' }] }])
        allow(va_rule_transformer).to receive(:super).and_return(result_hash)

        va_rule_transformer.transform(result_hash, object, options)
        expect(va_rule_transformer.dependency_hash).to eq({ dependencies: [{ name: 'priority', value: '1' }] })
      end
    end
  end
end
