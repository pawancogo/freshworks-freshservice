# frozen_string_literal: true

RSpec.describe 'ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase', type: :unit do
  # Create a mock SandboxSdk::Util module inside the describe context
  module SandboxSdk
    module Util
      def fetch_sandbox_marker(*args)
        'sandbox_marker'
      end
    end
  end

  require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/business_rule_export_base"

  let(:described_class) { ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase }
  let(:business_rule) { instance_double('BusinessRule', workspace_id: 123) }
  let(:result_hash) { { rule_data: { action_data: { action: [] } } } }
  let(:options) { { key: 'value' } }
  let(:rule_data_transformer) { instance_double('RuleDataTransformer') }
  let(:model_obj) { instance_double('ModelObject', class: double('Class', name: 'TestModel'), id: 456) }

  before do
    # Stub the RuleDataTransformer class
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigExport::RuleDataTransformer', Class.new)
    allow(ItilBusinessRule::Services::InstanceManagement::ConfigExport::RuleDataTransformer).to receive(:new).and_return(rule_data_transformer)
    allow(rule_data_transformer).to receive(:call).and_return(result_hash)

    # Spy on the fetch_sandbox_marker method
    allow_any_instance_of(described_class).to receive(:fetch_sandbox_marker).and_call_original
  end

  describe '#initialize' do
    it 'sets business_rule, result_hash, and options' do
      instance = described_class.new(business_rule: business_rule, result_hash: result_hash, options: options)

      expect(instance.business_rule).to eq(business_rule)
      expect(instance.result_hash).to eq(result_hash)
      expect(instance.options).to eq(options)
    end

    it 'sets default empty hash for options when not provided' do
      instance = described_class.new(business_rule: business_rule, result_hash: result_hash)

      expect(instance.business_rule).to eq(business_rule)
      expect(instance.result_hash).to eq(result_hash)
      expect(instance.options).to eq({})
    end

    it 'allows accessor methods to work' do
      instance = described_class.new(business_rule: business_rule, result_hash: result_hash, options: options)

      # Test getters
      expect(instance.business_rule).to eq(business_rule)
      expect(instance.result_hash).to eq(result_hash)
      expect(instance.options).to eq(options)

      # Test setters
      new_business_rule = instance_double('BusinessRule', workspace_id: 789)
      new_result_hash = { new_data: 'value' }
      new_options = { new_key: 'new_value' }

      instance.business_rule = new_business_rule
      instance.result_hash = new_result_hash
      instance.options = new_options

      expect(instance.business_rule).to eq(new_business_rule)
      expect(instance.result_hash).to eq(new_result_hash)
      expect(instance.options).to eq(new_options)
    end
  end

  describe '#transform' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'creates RuleDataTransformer and calls it with result_hash' do
      result = instance.transform

      expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::RuleDataTransformer).to have_received(:new).with(instance)
      expect(rule_data_transformer).to have_received(:call).with(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'returns the result from RuleDataTransformer' do
      transformed_result = { transformed: 'data' }
      allow(rule_data_transformer).to receive(:call).and_return(transformed_result)

      result = instance.transform

      expect(result).to eq(transformed_result)
    end
  end

  describe '#transform_field_name' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns the field_name unchanged by default' do
      expect(instance.transform_field_name('test_field', :ticket)).to eq('test_field')
    end

    it 'ignores the evaluate_on parameter' do
      expect(instance.transform_field_name('test_field', :change)).to eq('test_field')
    end

    it 'works with different field names and types' do
      expect(instance.transform_field_name('status', :ticket)).to eq('status')
      expect(instance.transform_field_name('priority', :problem)).to eq('priority')
      expect(instance.transform_field_name('custom_field', :change)).to eq('custom_field')
    end
  end

  describe '#transform_status_value' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns nil by default' do
      expect(instance.transform_status_value('Open')).to be_nil
    end

    it 'accepts any field_value parameter' do
      expect(instance.transform_status_value('Open')).to be_nil
      expect(instance.transform_status_value('Closed')).to be_nil
      expect(instance.transform_status_value(123)).to be_nil
      expect(instance.transform_status_value(nil)).to be_nil
    end
  end

  describe '#fields_based_on_type' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns nil by default' do
      expect(instance.fields_based_on_type(:ticket)).to be_nil
    end

    it 'accepts any type parameter' do
      expect(instance.fields_based_on_type(:ticket)).to be_nil
      expect(instance.fields_based_on_type(:problem)).to be_nil
      expect(instance.fields_based_on_type(:change)).to be_nil
      expect(instance.fields_based_on_type(nil)).to be_nil
    end

    it 'uses default parameter when not provided' do
      expect(instance.fields_based_on_type).to be_nil
    end
  end

  describe '#choice_column' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns :display_id by default' do
      field = instance_double('Field')
      expect(instance.choice_column(field, :ticket)).to eq(:display_id)
    end

    it 'ignores the field and type parameters' do
      field1 = instance_double('Field1')
      field2 = instance_double('Field2')

      expect(instance.choice_column(field1, :ticket)).to eq(:display_id)
      expect(instance.choice_column(field2, :problem)).to eq(:display_id)
    end

    it 'works with different field and type combinations' do
      expect(instance.choice_column(nil, nil)).to eq(:display_id)
      expect(instance.choice_column('field', 'type')).to eq(:display_id)
      expect(instance.choice_column(123, 456)).to eq(:display_id)
    end
  end

  describe '#add_sandbox_marker' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    context 'when model_obj is present' do
      it 'calls fetch_sandbox_marker with correct parameters' do
        configuration_type = :TestConfiguration

        instance.add_sandbox_marker(model_obj, configuration_type)

        expect(instance).to have_received(:fetch_sandbox_marker).with(
          business_rule,
          'TestModel',
          configuration_type,
          456,
          :rule_data,
          123,
          :sandbox
        )
      end

      it 'works with different configuration types' do
        instance.add_sandbox_marker(model_obj, :FieldConfiguration)
        instance.add_sandbox_marker(model_obj, :PicklistConfiguration)
        instance.add_sandbox_marker(model_obj, :StatusConfiguration)

        expect(instance).to have_received(:fetch_sandbox_marker).exactly(3).times
      end
    end

    context 'when model_obj is falsy' do
      it 'returns early without calling fetch_sandbox_marker when nil' do
        allow(instance).to receive(:fetch_sandbox_marker)

        result = instance.add_sandbox_marker(nil, :TestConfiguration)

        expect(result).to be_nil
        expect(instance).not_to have_received(:fetch_sandbox_marker)
      end

      it 'returns early without calling fetch_sandbox_marker when false' do
        allow(instance).to receive(:fetch_sandbox_marker)

        result = instance.add_sandbox_marker(false, :TestConfiguration)

        expect(result).to be_nil
        expect(instance).not_to have_received(:fetch_sandbox_marker)
      end
    end

    context 'when field is provided' do
      let(:field) { instance_double('Field') }

      before do
        allow(business_rule).to receive(:sandbox_data).and_return(
          api_markers: [
            { marker_id: 'sandbox_marker' }
          ]
        )
      end

      it 'calls add_filter_conditions_to_marker when matching marker exists' do
        allow(instance).to receive(:add_filter_conditions_to_marker)

        instance.add_sandbox_marker(model_obj, :TestConfiguration, field: field)

        expect(instance).to have_received(:add_filter_conditions_to_marker).with(
          { marker_id: 'sandbox_marker' },
          field
        )
      end

      it 'does not call add_filter_conditions_to_marker when no matching marker exists' do
        allow(business_rule).to receive(:sandbox_data).and_return(
          api_markers: [
            { marker_id: 'some_other_marker' }
          ]
        )
        allow(instance).to receive(:add_filter_conditions_to_marker)

        instance.add_sandbox_marker(model_obj, :TestConfiguration, field: field)

        expect(instance).not_to have_received(:add_filter_conditions_to_marker)
      end
    end
  end

  describe '#marker_entity_id' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns model_obj.id by default' do
      expect(instance.marker_entity_id(model_obj, nil)).to eq(456)
    end

    it 'uses overridden marker_entity_id in subclass' do
      subclass = Class.new(described_class) do
        def marker_entity_id(model_obj, field)
          "#{model_obj.id}$$#{field}"
        end
      end

      field = 'status'
      allow(business_rule).to receive(:sandbox_data).and_return(api_markers: [])
      subclass_instance = subclass.new(
        business_rule: business_rule,
        result_hash: result_hash,
        options: options
      )

      subclass_instance.add_sandbox_marker(model_obj, :TestConfiguration, field: field)

      expect(subclass_instance).to have_received(:fetch_sandbox_marker).with(
        business_rule,
        'TestModel',
        :TestConfiguration,
        '456$$status',
        :rule_data,
        123,
        :sandbox
      )
    end
  end

  describe '#add_filter_conditions_to_marker' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'returns nil by default' do
      result = instance.add_filter_conditions_to_marker(
        { marker_id: 'sandbox_marker' },
        'field'
      )

      expect(result).to be_nil
    end

    it 'does not mutate the marker object by default' do
      marker = { marker_id: 'sandbox_marker' }
      original = marker.dup

      instance.add_filter_conditions_to_marker(marker, 'field')

      expect(marker).to eq(original)
    end
  end

  describe 'integration scenarios' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'handles complete workflow with all methods' do
      transformed_result = instance.transform
      field_name = instance.transform_field_name('test_field', :ticket)
      status_value = instance.transform_status_value('Open')
      fields = instance.fields_based_on_type(:ticket)
      choice_col = instance.choice_column(model_obj, :ticket)
      marker_result = instance.add_sandbox_marker(model_obj, :TestConfiguration)

      expect(transformed_result).to eq(result_hash)
      expect(field_name).to eq('test_field')
      expect(status_value).to be_nil
      expect(fields).to be_nil
      expect(choice_col).to eq(:display_id)
      expect(marker_result).to eq('sandbox_marker')
    end

    it 'handles edge cases with various parameter types' do
      expect(instance.transform_field_name(nil, nil)).to be_nil
      expect(instance.transform_field_name(123, 456)).to eq(123)
      expect(instance.transform_field_name([], {})).to eq([])

      expect(instance.transform_status_value(nil)).to be_nil
      expect(instance.transform_status_value(123)).to be_nil
      expect(instance.transform_status_value([])).to be_nil

      expect(instance.fields_based_on_type(nil)).to be_nil
      expect(instance.fields_based_on_type(123)).to be_nil
      expect(instance.fields_based_on_type([])).to be_nil

      expect(instance.choice_column(nil, nil)).to eq(:display_id)
      expect(instance.choice_column(123, 456)).to eq(:display_id)
      expect(instance.choice_column([], {})).to eq(:display_id)
    end

    it 'handles different business_rule configurations' do
      business_rule1 = instance_double('BusinessRule', workspace_id: 111)
      business_rule2 = instance_double('BusinessRule', workspace_id: 222)

      instance1 = described_class.new(business_rule: business_rule1, result_hash: result_hash, options: options)
      instance2 = described_class.new(business_rule: business_rule2, result_hash: result_hash, options: options)

      instance1.add_sandbox_marker(model_obj, :TestConfiguration)
      instance2.add_sandbox_marker(model_obj, :TestConfiguration)

      expect(instance1).to have_received(:fetch_sandbox_marker).with(
        business_rule1, 'TestModel', :TestConfiguration, 456, :rule_data, 111, :sandbox
      )
      expect(instance2).to have_received(:fetch_sandbox_marker).with(
        business_rule2, 'TestModel', :TestConfiguration, 456, :rule_data, 222, :sandbox
      )
    end

    context 'workspace_id handling' do
      it 'uses model_obj.workspace_id when model_obj responds to workspace_id' do
        model_with_workspace = instance_double('ModelWithWorkspace',
          class: double('Class', name: 'ModelWithWorkspace'),
          id: 789,
          workspace_id: 999
        )

        instance.add_sandbox_marker(model_with_workspace, :TestConfiguration)

        expect(instance).to have_received(:fetch_sandbox_marker).with(
          business_rule, 'ModelWithWorkspace', :TestConfiguration, 789, :rule_data, 999, :sandbox
        )
      end

      it 'falls back to business_rule.workspace_id when model_obj does not respond to workspace_id' do
        model_without_workspace = instance_double('ModelWithoutWorkspace',
          class: double('Class', name: 'ModelWithoutWorkspace'),
          id: 555
        )

        instance.add_sandbox_marker(model_without_workspace, :TestConfiguration)

        expect(instance).to have_received(:fetch_sandbox_marker).with(
          business_rule, 'ModelWithoutWorkspace', :TestConfiguration, 555, :rule_data, 123, :sandbox
        )
      end
    end
  end

  describe 'inheritance and overriding' do
    let(:subclass) do
      Class.new(described_class) do
        def transform_field_name(field_name, _evaluate_on)
          "transformed_#{field_name}"
        end

        def transform_status_value(field_value)
          "status_#{field_value}"
        end

        def fields_based_on_type(type)
          "fields_for_#{type}"
        end

        def choice_column(field, type)
          :custom_column
        end
      end
    end

    let(:subclass_instance) { subclass.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'allows subclasses to override methods' do
      expect(subclass_instance.transform_field_name('test', :ticket)).to eq('transformed_test')
      expect(subclass_instance.transform_status_value('Open')).to eq('status_Open')
      expect(subclass_instance.fields_based_on_type(:ticket)).to eq('fields_for_ticket')
      expect(subclass_instance.choice_column(model_obj, :ticket)).to eq(:custom_column)
    end
  end
end
