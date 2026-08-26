# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_export/conditions_transformer"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer, type: :unit do
  let(:context) { instance_double('BusinessRuleExportBase') }
  let(:field) { instance_double('TestField', name: 'test_field', default_field?: false) }
  let(:default_field) { instance_double('TestField', name: 'default_field', default_field?: true) }
  let(:value_transformer) { instance_double('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer') }

  before do
    # Stub ValueTransformer
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer', Class.new)
    allow(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer).to receive(:new).and_return(value_transformer)

    # Setup context stubs
    allow(context).to receive(:fields_based_on_type).and_return([field, default_field])
    allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
    allow(context).to receive(:field_configuration_type).and_return(:FieldConfiguration)
    allow(context).to receive(:field_api_name) { |field_name, _field_type| field_name }

    # Stub field methods
    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:eql?).with('test_field').and_return(true)
    allow(field).to receive(:try).with(:default_field?).and_return(false)
    allow(field).to receive(:blank?).and_return(false)

    allow(default_field).to receive(:name).and_return('default_field')
    allow(default_field).to receive(:eql?).with('default_field').and_return(true)
    allow(default_field).to receive(:try).with(:default_field?).and_return(true)
    allow(default_field).to receive(:blank?).and_return(false)

    # Stub for arrays - most arrays should not be blank and should be present
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)

    # Stub for nil - most nil values should be blank and not present
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)

    # Stub ValueTransformer methods
    allow(value_transformer).to receive(:transform_value).and_return('transformed_value')

  end

  subject(:transformer) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(transformer.instance_variable_get(:@context)).to eq(context)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end
  end

  describe '#call' do
    let(:condition) { { name: 'test_field', value: 'test_value', evaluate_on: 'ticket' } }

    it 'calls transform_custom_field_value' do
      expect(transformer).to receive(:transform_custom_field_value).with(condition).and_return(condition)
      transformer.call(condition)
    end

    it 'calls transform_custom_field_name' do
      expect(transformer).to receive(:transform_custom_field_name).with(condition).and_return(condition)
      transformer.call(condition)
    end

    it 'returns the condition' do
      allow(context).to receive(:field_api_name) { |field_name, _field_type| field_name }
      result = transformer.call(condition)
      expect(result).to eq(condition)
    end
  end

  describe '#transform_custom_field_name' do
    let(:condition_data) { { name: 'test_field', evaluate_on: 'ticket' } }

    it 'transforms field name using field_api_name' do
      expect(transformer).to receive(:field_api_name).with('test_field', :ticket).and_return('transformed_field')
      result = transformer.send(:transform_custom_field_name, condition_data)
      expect(result[:name]).to eq('transformed_field')
    end

    it 'converts evaluate_on to symbol' do
      condition_data[:evaluate_on] = 'change'
      expect(transformer).to receive(:field_api_name).with('test_field', :change).and_return('transformed_field')
      transformer.send(:transform_custom_field_name, condition_data)
    end

    it 'returns the condition_data' do
      allow(context).to receive(:field_api_name) { |field_name, _field_type| field_name }
      result = transformer.send(:transform_custom_field_name, condition_data)
      expect(result).to eq(condition_data)
    end
  end

  describe '#transform_custom_field_value' do
    context 'when field_value is blank' do
      let(:condition) { { value: nil, name: 'test_field' } }

      it 'returns condition without transformation' do
        result = transformer.send(:transform_custom_field_value, condition)
        expect(result).to eq(condition)
      end
    end

    context 'when field_value is empty string' do
      let(:condition) { { value: '', name: 'test_field' } }

      it 'returns condition without transformation' do
        result = transformer.send(:transform_custom_field_value, condition)
        expect(result).to eq(condition)
      end
    end

    context 'when field_value is present' do
      let(:condition) { { value: 'test_value', name: 'test_field', evaluate_on: 'ticket' } }

      it 'uses data_source when present' do
        condition[:data_source] = 'custom_field'
        expect(value_transformer).to receive(:transform_value).with(:custom_field, 'test_value', :condition, 'ticket')
        transformer.send(:transform_custom_field_value, condition)
      end

      it 'uses name when data_source is not present' do
        expect(value_transformer).to receive(:transform_value).with(:test_field, 'test_value', :condition, 'ticket')
        transformer.send(:transform_custom_field_value, condition)
      end

      it 'converts field_name to symbol' do
        expect(value_transformer).to receive(:transform_value).with(:test_field, 'test_value', :condition, 'ticket')
        transformer.send(:transform_custom_field_value, condition)
      end

      context 'when placeholder is present' do
        let(:condition) { { value: 'ticket.subject', placeholder: true, name: 'test_field', evaluate_on: 'ticket' } }

        it 'calls transform_placeholder_value' do
          expect(transformer).to receive(:transform_placeholder_value).with('ticket.subject').and_return('transformed_placeholder')
          result = transformer.send(:transform_custom_field_value, condition)
          expect(result[:value]).to eq('transformed_placeholder')
        end
      end

      context 'when placeholder is not present' do
        let(:condition) { { value: 'test_value', placeholder: false, name: 'test_field', evaluate_on: 'ticket' } }

        it 'calls ValueTransformer.transform_value' do
          expect(value_transformer).to receive(:transform_value).with(:test_field, 'test_value', :condition, 'ticket')
          transformer.send(:transform_custom_field_value, condition)
        end
      end

      it 'returns the condition' do
        result = transformer.send(:transform_custom_field_value, condition)
        expect(result).to eq(condition)
      end
    end
  end

  describe '#transform_placeholder_value' do
    it 'splits field_value and transforms the field name' do
      expect(transformer).to receive(:field_api_name).with('subject', 'ticket').and_return('transformed_subject')
      result = transformer.send(:transform_placeholder_value, 'ticket.subject')
      expect(result).to eq('ticket.transformed_subject')
    end

    it 'returns original field_value when field_api_name returns blank' do
      expect(transformer).to receive(:field_api_name).with('unknown_field', 'ticket').and_return('')
      result = transformer.send(:transform_placeholder_value, 'ticket.unknown_field')
      expect(result).to eq('ticket.unknown_field')
    end

    it 'handles different field types' do
      expect(transformer).to receive(:field_api_name).with('status', 'change').and_return('transformed_status')
      result = transformer.send(:transform_placeholder_value, 'change.status')
      expect(result).to eq('change.transformed_status')
    end
  end

  describe '#field_api_name' do
    context 'when field is found and not default' do
      it 'returns sandbox marker' do
        expect(context).to receive(:field_api_name).with('test_field', :ticket).and_return('sandbox_marker')
        result = transformer.send(:field_api_name, 'test_field', :ticket)
        expect(result).to eq('sandbox_marker')
      end

      it 'uses custom field_type' do
        expect(context).to receive(:field_api_name).with('test_field', :change).and_return('sandbox_marker')
        result = transformer.send(:field_api_name, 'test_field', :change)
        expect(result).to eq('sandbox_marker')
      end
    end

    context 'when field is not found' do
      it 'returns original field_name' do
        expect(context).to receive(:field_api_name).with('unknown_field', :ticket).and_return('unknown_field')
        result = transformer.send(:field_api_name, 'unknown_field', :ticket)
        expect(result).to eq('unknown_field')
      end
    end

    context 'when field is found but is default field' do
      it 'returns original field_name' do
        expect(context).to receive(:field_api_name).with('default_field', :ticket).and_return('default_field')
        result = transformer.send(:field_api_name, 'default_field', :ticket)
        expect(result).to eq('default_field')
      end
    end

    context 'when field is blank' do
      it 'returns original field_name' do
        expect(context).to receive(:field_api_name).with('test_field', :ticket).and_return('test_field')
        result = transformer.send(:field_api_name, 'test_field', :ticket)
        expect(result).to eq('test_field')
      end
    end

    it 'uses :ticket as default field_type' do
      expect(context).to receive(:field_api_name).with('test_field', :ticket).and_return('sandbox_marker')
      result = transformer.send(:field_api_name, 'test_field')
      expect(result).to eq('sandbox_marker')
    end
  end

  describe 'edge cases and error handling' do
    it 'handles nil condition in call' do
      expect { transformer.call(nil) }.to raise_error(NoMethodError)
    end

    it 'handles empty condition hash' do
      condition = {}
      expect { transformer.call(condition) }.to raise_error(NoMethodError)
    end

    it 'handles condition with only name' do
      condition = { name: 'test_field' }
      expect { transformer.call(condition) }.to raise_error(NoMethodError)
    end

    it 'handles condition with only value' do
      condition = { value: 'test_value' }
      expect { transformer.call(condition) }.to raise_error(NoMethodError)
    end

    it 'handles malformed placeholder value' do
      allow(context).to receive(:field_api_name).with(nil, 'invalid_format').and_return('')
      result = transformer.send(:transform_placeholder_value, 'invalid_format')
      expect(result).to eq('invalid_format')
    end

    it 'handles empty placeholder value' do
      allow(context).to receive(:field_api_name).with(nil, nil).and_return('')
      result = transformer.send(:transform_placeholder_value, '')
      expect(result).to eq('')
    end
  end
end
