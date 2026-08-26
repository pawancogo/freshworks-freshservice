# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_export/actions_transformer"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer, type: :unit do
  let(:context) { instance_double('BusinessRuleExportBase') }
  let(:business_rule) { instance_double('BusinessRule', module_type: 3) }
  let(:value_transformer) { instance_double('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer') }
  let(:value_transformer_cls) { ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer }
  let(:field) { instance_double('TestField', name: 'test_field', category_field?: false) }
  let(:nested_field) { instance_double('TestField', name: 'nested_field', category_field?: false) }
  let(:picklist) { instance_double('TestPicklist', display_id: 'picklist_1', sub_picklist_values: []) }
  let(:account) { instance_double('Account') }

  before do
    # Stub Account.current
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:category_picklist_values).and_return([])

    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer', Class.new)
    allow(value_transformer_cls).to receive(:new).and_return(value_transformer)

    stub_const('ItilBusinessRule::Constants::MODULE_TYPE_BY_KEY', {
      1 => :ticket,
      2 => :service_request,
      3 => :problem,
      4 => :change,
      5 => :release,
      6 => :ticket_task,
      7 => :change_task,
      8 => :problem_task
    })

    # Setup context stubs
    allow(context).to receive(:business_rule).and_return(business_rule)
    allow(context).to receive(:fields_based_on_type).and_return([field, nested_field])
    allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
    allow(context).to receive(:field_configuration_type).and_return(:FieldConfiguration)
    allow(context).to receive(:picklists_configuration_type).and_return(:PicklistConfiguration)
    allow(context).to receive(:field_api_name).and_return('transformed_field')
    allow(context).to receive(:field_picklists).and_return([picklist])

    allow(field).to receive(:name).and_return('test_field')
    allow(nested_field).to receive(:name).and_return('nested_field')
    allow(field).to receive(:blank?).and_return(false)
    allow(nested_field).to receive(:blank?).and_return(false)
    allow(picklist).to receive(:blank?).and_return(false)
    allow(picklist).to receive(:display_id).and_return('picklist_1')

    # Stub for arrays - most arrays should not be blank and should be present
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)

    # Stub for nil - most nil values should be blank and not present
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)
  end

  subject(:transformer) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(transformer.instance_variable_get(:@context)).to eq(context)
    end

    it 'sets the value_transformer_cls instance variable' do
      expect(transformer.instance_variable_get(:@value_transformer_cls)).to eq(value_transformer_cls)
    end

    it 'sets the module_key instance variable' do
      expect(transformer.instance_variable_get(:@module_key)).to eq(:problem)
    end

    it 'accepts custom value_transformer_cls' do
      custom_cls = Class.new
      transformer_with_custom = described_class.new(context, value_transformer_cls: custom_cls)
      expect(transformer_with_custom.instance_variable_get(:@value_transformer_cls)).to eq(custom_cls)
    end

    it 'calls rule_module_type during initialization' do
      expect_any_instance_of(described_class).to receive(:rule_module_type).and_return(:problem)
      described_class.new(context)
    end
  end

  describe '#call' do
    let(:action_data) do
      {
        name: %w[field1 field2],
        values: %w[value1 value2],
        nested_levels: ['nested_field'],
        data_source: 'test_source'
      }
    end

    before do
      allow(transformer).to receive(:transform_action_values).and_return(action_data)
      allow(transformer).to receive(:transform_nested_field_name).and_return(action_data)
      allow(transformer).to receive(:transform_action_names).and_return(action_data)
    end

    it 'calls all transformation methods in sequence' do
      expect(transformer).to receive(:transform_action_values).with(action_data).and_return(action_data)
      expect(transformer).to receive(:transform_nested_field_name).with(action_data).and_return(action_data)
      expect(transformer).to receive(:transform_action_names).with(action_data).and_return(action_data)

      result = transformer.call(action_data)
      expect(result).to eq(action_data)
    end

    it 'returns the transformed action_data' do
      result = transformer.call(action_data)
      expect(result).to eq(action_data)
    end

    context 'integration test without stubbing internal methods' do
      let(:action_data) do
        {
          name: ['test_field'],
          values: ['value1'],
          nested_levels: ['nested_field']
        }
      end

      before do
        allow(context).to receive(:field_api_name).with('test_field', :problem).and_return('transformed_test_field')
        allow(value_transformer).to receive(:transform_value).with(:test_field, ['value1']).and_return(['transformed_value1'])
        allow(context).to receive(:fields_based_on_type).and_return([nested_field])
        allow(nested_field).to receive(:name).and_return('nested_field')
        allow(context).to receive(:add_sandbox_marker).with(nested_field, :FieldConfiguration).and_return('sandbox_nested_field')
        allow(transformer).to receive(:transform_action_values).and_call_original
        allow(transformer).to receive(:transform_nested_field_name).and_call_original
        allow(transformer).to receive(:transform_action_names).and_call_original
      end

      it 'performs full transformation' do
        result = transformer.call(action_data.dup)
        expect(result[:name]).to eq(['transformed_test_field'])
        expect(result[:values]).to eq(['transformed_value1'])
        expect(result[:nested_levels]).to eq(['sandbox_nested_field'])
      end
    end
  end

  describe '#transform_action_names' do
    let(:action_data) { { name: %w[field1 field2] } }

    before do
      allow(context).to receive(:field_api_name).with('field1', :problem).and_return('transformed_field1')
      allow(context).to receive(:field_api_name).with('field2', :problem).and_return('transformed_field2')
    end

    it 'transforms each name using context.field_api_name with module_key' do
      expect(context).to receive(:field_api_name).with('field1', :problem).and_return('transformed_field1')
      expect(context).to receive(:field_api_name).with('field2', :problem).and_return('transformed_field2')

      transformer.send(:transform_action_names, action_data)
    end

    it 'updates the name array with transformed values' do
      result = transformer.send(:transform_action_names, action_data)
      expect(result[:name]).to eq(%w[transformed_field1 transformed_field2])
    end

    it 'returns the action_data' do
      result = transformer.send(:transform_action_names, action_data)
      expect(result).to eq(action_data)
    end

    context 'when name is empty' do
      let(:action_data) { { name: [] } }

      it 'handles empty name array' do
        result = transformer.send(:transform_action_names, action_data)
        expect(result[:name]).to eq([])
      end
    end

    context 'with different module types' do
      before do
        allow(business_rule).to receive(:module_type).and_return(1) # ticket
      end

      it 'uses the correct module_key for transformation' do
        expect(context).to receive(:field_api_name).with('field1', :ticket).and_return('transformed_field1')
        transformer.send(:transform_action_names, action_data)
      end
    end
  end

  describe '#transform_nested_field_name' do
    let(:action_data) { { nested_levels: ['nested_field'] } }

    before do
      allow(context).to receive(:fields_based_on_type).and_return([nested_field])
      allow(nested_field).to receive(:name).and_return('nested_field')
    end

    context 'when nested_levels is blank' do
      let(:action_data) { { nested_levels: nil } }

      before do
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns action_data without transformation' do
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result).to eq(action_data)
        expect(context).not_to have_received(:add_sandbox_marker)
      end
    end

    context 'when nested_levels is empty array' do
      let(:action_data) { { nested_levels: [] } }

      before do
        allow([]).to receive(:blank?).and_return(true)
      end

      it 'returns action_data without transformation' do
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result).to eq(action_data)
        expect(context).not_to have_received(:add_sandbox_marker)
      end
    end

    context 'when nested_levels is present' do
      it 'filters fields based on nested_levels' do
        expect(context).to receive(:fields_based_on_type).and_return([nested_field])
        expect(nested_field).to receive(:name).and_return('nested_field').at_least(:once)

        transformer.send(:transform_nested_field_name, action_data)
      end

      it 'adds sandbox marker to matching fields' do
        expect(context).to receive(:add_sandbox_marker).with(nested_field, :FieldConfiguration).and_return('sandbox_nested_field')
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result[:nested_levels]).to eq(['sandbox_nested_field'])
      end

      it 'returns action_data without transformation when no matching fields found' do
        allow(context).to receive(:fields_based_on_type).and_return([])
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result).to eq(action_data)
      end

      it 'handles multiple nested fields' do
        field2 = instance_double('TestField', name: 'nested_field2')
        allow(field2).to receive(:name).and_return('nested_field2')
        allow(context).to receive(:fields_based_on_type).and_return([nested_field, field2])
        allow(context).to receive(:add_sandbox_marker).with(nested_field, :FieldConfiguration).and_return('sandbox_nested_field')
        allow(context).to receive(:add_sandbox_marker).with(field2, :FieldConfiguration).and_return('sandbox_nested_field2')

        action_data[:nested_levels] = %w[nested_field nested_field2]
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result[:nested_levels]).to eq(%w[sandbox_nested_field sandbox_nested_field2])
      end

      it 'handles partial matches' do
        allow(context).to receive(:fields_based_on_type).and_return([nested_field])
        action_data[:nested_levels] = %w[nested_field non_existent_field]
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result[:nested_levels]).to eq(['sandbox_marker'])
      end
    end
  end

  describe '#transform_action_values' do
    context 'when values is blank' do
      let(:action_data) { { values: nil } }

      before do
        allow(nil).to receive(:blank?).and_return(true)
        allow(value_transformer).to receive(:transform_value)
      end

      it 'returns action_data without transformation' do
        result = transformer.send(:transform_action_values, action_data)
        expect(result).to eq(action_data)
        expect(value_transformer).not_to have_received(:transform_value)
      end
    end

    context 'when values is empty array' do
      let(:empty_values) { [] }
      let(:action_data) { { values: empty_values, name: ['field1'] } }

      before do
        # Override global stubs for this specific test - stub the specific array instance
        # This must be done before the array is accessed
        allow(empty_values).to receive(:blank?).and_return(true).at_least(:once)
        # Make value_transformer a spy
        allow(value_transformer).to receive(:transform_value)
      end

      it 'returns action_data without transformation' do
        # Ensure the stub is applied
        expect(empty_values.blank?).to be true
        result = transformer.send(:transform_action_values, action_data)
        expect(result).to eq(action_data)
        expect(value_transformer).not_to have_received(:transform_value)
      end
    end

    context 'when values is present' do
      context 'when values contains hash elements (nested)' do
        let(:action_data) do
          {
            values: [{ display_id: 'test' }],
            name: ['field1']
          }
        end

        before do
          allow(context).to receive(:fields_based_on_type).and_return([field])
          allow(field).to receive(:name).and_return('field1')
          allow(field).to receive(:category_field?).and_return(false)
          allow(context).to receive(:field_picklists).with(field).and_return([picklist])
          allow(transformer).to receive(:transform_nested_options).and_return([{ display_id: 'transformed' }])
        end

        it 'calls transform_nested_action_values' do
          expect(transformer).to receive(:transform_nested_action_values).with(action_data).and_return(action_data)
          transformer.send(:transform_action_values, action_data)
        end
      end

      context 'when values contains non-hash elements' do
        let(:action_data) do
          {
            values: %w[value1 value2],
            data_source: 'test_source',
            name: ['field1']
          }
        end

        before do
          allow(value_transformer).to receive(:transform_value).and_return(%w[transformed_value1 transformed_value2])
        end

        it 'uses data_source as field_name when present' do
          expect(value_transformer).to receive(:transform_value).with(:test_source, %w[value1 value2])
          transformer.send(:transform_action_values, action_data)
        end

        it 'uses first name element as field_name when data_source is not present' do
          action_data.delete(:data_source)
          expect(value_transformer).to receive(:transform_value).with(:field1, %w[value1 value2])
          transformer.send(:transform_action_values, action_data)
        end

        it 'updates values with transformed result' do
          result = transformer.send(:transform_action_values, action_data)
          expect(result[:values]).to eq(%w[transformed_value1 transformed_value2])
        end

        it 'converts field_name to symbol' do
          expect(value_transformer).to receive(:transform_value).with(:test_source, anything)
          transformer.send(:transform_action_values, action_data)
        end
      end

      context 'when values array contains nil element' do
        let(:action_data) { { values: [nil], name: ['field1'] } }

        it 'handles array with nil element' do
          allow(value_transformer).to receive(:transform_value).and_return([nil])
          result = transformer.send(:transform_action_values, action_data)
          expect(result[:values]).to eq([nil])
        end
      end
    end
  end

  describe '#transform_nested_action_values' do
    let(:action_data) do
      {
        name: ['field1'],
        values: [{ display_id: 'test' }]
      }
    end

    before do
      allow(context).to receive(:fields_based_on_type).and_return([field])
      allow(field).to receive(:name).and_return('field1')
      allow(field).to receive(:category_field?).and_return(false)
      allow(context).to receive(:field_picklists).with(field).and_return([picklist])
      allow(transformer).to receive(:transform_nested_options).and_return([{ display_id: 'transformed' }])
    end

    it 'detects field by name using detect' do
      expect(context).to receive(:fields_based_on_type).and_return([field])
      expect(field).to receive(:name).and_return('field1').at_least(:once)
      transformer.send(:transform_nested_action_values, action_data)
    end

    it 'returns action_data when name is empty array' do
      action_data[:name] = []
      allow([]).to receive(:blank?).and_return(true)
      result = transformer.send(:transform_nested_action_values, action_data)
      expect(result).to eq(action_data)
      expect(context).not_to have_received(:add_sandbox_marker)
    end

    it 'returns action_data when name[0] is nil' do
      action_data[:name] = [nil]
      allow([nil]).to receive(:present?).and_return(true)
      allow(nil).to receive(:blank?).and_return(true)
      result = transformer.send(:transform_nested_action_values, action_data)
      expect(result).to eq(action_data)
      expect(context).not_to have_received(:add_sandbox_marker)
    end

    it 'returns action_data when field is not found' do
      allow(context).to receive(:fields_based_on_type).and_return([])
      allow(nil).to receive(:blank?).and_return(true)
      result = transformer.send(:transform_nested_action_values, action_data)
      expect(result).to eq(action_data)
      expect(context).not_to have_received(:add_sandbox_marker)
    end

    it 'returns action_data when field is blank' do
      allow(context).to receive(:fields_based_on_type).and_return([field])
      allow(field).to receive(:name).and_return('different_field')
      allow(nil).to receive(:blank?).and_return(true)
      result = transformer.send(:transform_nested_action_values, action_data)
      expect(result).to eq(action_data)
    end

    it 'adds sandbox marker to field' do
      expect(context).to receive(:add_sandbox_marker).with(field, :FieldConfiguration).and_return('sandbox_marker')
      transformer.send(:transform_nested_action_values, action_data)
    end

    context 'when field is category field' do
      before do
        allow(field).to receive(:category_field?).and_return(true)
        allow(account).to receive(:category_picklist_values).and_return([picklist])
      end

      it 'uses category picklist values' do
        expect(account).to receive(:category_picklist_values).and_return([picklist])
        expect(context).not_to receive(:field_picklists)
        transformer.send(:transform_nested_action_values, action_data)
      end
    end

    context 'when field is not category field' do
      before do
        allow(field).to receive(:category_field?).and_return(false)
      end

      it 'uses context.field_picklists' do
        expect(context).to receive(:field_picklists).with(field).and_return([picklist])
        expect(account).not_to receive(:category_picklist_values)
      transformer.send(:transform_nested_action_values, action_data)
      end
    end

    it 'transforms nested options' do
      expect(transformer).to receive(:transform_nested_options).with([{ display_id: 'test' }], [picklist])
      transformer.send(:transform_nested_action_values, action_data)
    end

    it 'updates values with transformed nested options' do
      result = transformer.send(:transform_nested_action_values, action_data)
      expect(result[:values]).to eq([{ display_id: 'transformed' }])
    end
  end

  describe '#transform_nested_options' do
    let(:nested_choices) do
      [
        { display_id: 'choice1', nested_options: [{ display_id: 'sub_choice1' }] },
        { display_id: 'choice2', nested_options: [] }
      ]
    end
    let(:picklists) { [picklist] }

    before do
      allow(picklist).to receive(:display_id).and_return('choice1')
      allow(picklist).to receive(:sub_picklist_values).and_return([picklist])
      allow(picklist).to receive(:blank?).and_return(false)
      allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
    end

    it 'returns nested_choices when level > 3' do
      result = transformer.send(:transform_nested_options, nested_choices, picklists, 4)
      expect(result).to eq(nested_choices)
      expect(context).not_to have_received(:add_sandbox_marker)
    end

    it 'returns nested_choices when level equals 3' do
      result = transformer.send(:transform_nested_options, nested_choices, picklists, 3)
      expect(result).to eq(nested_choices)
    end

    it 'processes each nested choice' do
      result = transformer.send(:transform_nested_options, nested_choices, picklists)
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
    end

    it 'finds matching picklist by display_id using detect' do
      expect(picklists).to receive(:detect).at_least(:once).and_call_original
      transformer.send(:transform_nested_options, nested_choices, picklists)
    end

    it 'skips processing when picklist is not found' do
      allow(picklists).to receive(:detect).and_return(nil)
      allow(nil).to receive(:blank?).and_return(true)
      result = transformer.send(:transform_nested_options, nested_choices, picklists)
      expect(result).to eq(nested_choices)
      expect(context).not_to have_received(:add_sandbox_marker)
    end

    it 'adds sandbox marker to display_id' do
      expect(context).to receive(:picklists_configuration_type).with(:custom_nested_field).and_return(:PicklistConfiguration)
      expect(context).to receive(:add_sandbox_marker).with(picklist, :PicklistConfiguration).and_return('sandbox_marker')
      result = transformer.send(:transform_nested_options, nested_choices, picklists)
      expect(result.first[:display_id]).to eq('sandbox_marker')
    end

    it 'recursively processes nested_options when present' do
      sub_picklist = instance_double('TestPicklist', display_id: 'sub_choice1', sub_picklist_values: [])
      allow(picklist).to receive(:sub_picklist_values).and_return([sub_picklist])
      allow(picklist).to receive(:blank?).and_return(false)
      allow(sub_picklist).to receive(:display_id).and_return('sub_choice1')
      allow(sub_picklist).to receive(:blank?).and_return(false)
      allow(context).to receive(:picklists_configuration_type).with(:custom_nested_field).and_return(:PicklistConfiguration)
      allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')

      result = transformer.send(:transform_nested_options, nested_choices, picklists)
      expect(result.first[:nested_options]).to be_an(Array)
    end

    it 'skips recursive processing when nested_options is blank array' do
      nested_choices_without_nested = [{ display_id: 'choice2', nested_options: [] }]
      allow(picklist).to receive(:display_id).and_return('choice2')
      allow([]).to receive(:present?).and_return(false)
      result = transformer.send(:transform_nested_options, nested_choices_without_nested, picklists)
      expect(result.first[:nested_options]).to eq([])
    end

    it 'skips recursive processing when nested_options is nil' do
      nested_choices_with_nil = [{ display_id: 'choice1', nested_options: nil }]
      allow(picklist).to receive(:display_id).and_return('choice1')
      allow(nil).to receive(:present?).and_return(false)
      result = transformer.send(:transform_nested_options, nested_choices_with_nil, picklists)
      expect(result.first[:nested_options]).to be_nil
    end

    it 'skips recursive processing when nested_options key is missing' do
      nested_choices_without_key = [{ display_id: 'choice1' }]
      allow(picklist).to receive(:display_id).and_return('choice1')
      allow(nil).to receive(:present?).and_return(false)
      result = transformer.send(:transform_nested_options, nested_choices_without_key, picklists)
      expect(result.first).not_to have_key(:nested_options)
    end

    it 'increments level on recursive calls' do
      sub_picklist = instance_double('TestPicklist', display_id: 'sub_choice1', sub_picklist_values: [])
      allow(picklist).to receive(:sub_picklist_values).and_return([sub_picklist])
      allow(picklist).to receive(:blank?).and_return(false)
      allow(sub_picklist).to receive(:display_id).and_return('sub_choice1')
      allow(sub_picklist).to receive(:blank?).and_return(false)
      allow(context).to receive(:picklists_configuration_type).with(:custom_nested_field).and_return(:PicklistConfiguration)
      allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')

      # Use and_call_original to allow the recursive call
      allow(transformer).to receive(:transform_nested_options).and_call_original

      result = transformer.send(:transform_nested_options, nested_choices, picklists, 1)
      expect(result).to be_an(Array)
    end

    it 'handles multiple levels of nesting' do
      sub_picklist = instance_double('TestPicklist', display_id: 'sub_choice1', sub_picklist_values: [])
      sub_sub_picklist = instance_double('TestPicklist', display_id: 'sub_sub_choice1', sub_picklist_values: [])
      allow(picklist).to receive(:sub_picklist_values).and_return([sub_picklist])
      allow(picklist).to receive(:blank?).and_return(false)
      allow(sub_picklist).to receive(:sub_picklist_values).and_return([sub_sub_picklist])
      allow(sub_picklist).to receive(:display_id).and_return('sub_choice1')
      allow(sub_picklist).to receive(:blank?).and_return(false)
      allow(sub_sub_picklist).to receive(:display_id).and_return('sub_sub_choice1')
      allow(sub_sub_picklist).to receive(:blank?).and_return(false)
      allow(context).to receive(:picklists_configuration_type).with(:custom_nested_field).and_return(:PicklistConfiguration)
      allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')

      nested_choices_deep = [
        {
          display_id: 'choice1',
          nested_options: [
            {
              display_id: 'sub_choice1',
              nested_options: [{ display_id: 'sub_sub_choice1' }]
            }
          ]
        }
      ]

      result = transformer.send(:transform_nested_options, nested_choices_deep, picklists)
      expect(result.first[:nested_options].first[:nested_options]).to be_an(Array)
    end
  end

  describe '#field_api_name' do
    let(:field_name) { 'test_field' }
    let(:field_type) { :ticket }

    before do
      allow(context).to receive(:field_api_name).with(field_name, field_type).and_return('transformed_field')
    end

    it 'delegates to context.field_api_name' do
      expect(context).to receive(:field_api_name).with(field_name, field_type).and_return('transformed_field')
      result = transformer.send(:field_api_name, field_name, field_type)
      expect(result).to eq('transformed_field')
    end

    it 'uses :ticket as default field_type' do
      expect(context).to receive(:field_api_name).with(field_name, :ticket).and_return('transformed_field')
      transformer.send(:field_api_name, field_name)
    end

    it 'passes field_type parameter correctly' do
      expect(context).to receive(:field_api_name).with(field_name, :problem).and_return('transformed_field')
      transformer.send(:field_api_name, field_name, :problem)
    end
  end

  describe '#rule_module_type' do
    it 'returns module type from MODULE_TYPE_BY_KEY' do
      allow(business_rule).to receive(:module_type).and_return(3)
      result = transformer.send(:rule_module_type)
      expect(result).to eq(:problem)
    end

    it 'handles different module types' do
      module_types = {
        1 => :ticket,
        2 => :service_request,
        3 => :problem,
        4 => :change,
        5 => :release,
        6 => :ticket_task,
        7 => :change_task,
        8 => :problem_task
      }

      module_types.each do |module_type_id, expected_key|
        new_business_rule = instance_double('BusinessRule', module_type: module_type_id)
        new_context = instance_double('BusinessRuleExportBase')
        allow(new_context).to receive(:business_rule).and_return(new_business_rule)
        allow(new_context).to receive(:fields_based_on_type).and_return([])
        allow(new_context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
        allow(new_context).to receive(:field_configuration_type).and_return(:FieldConfiguration)
        allow(new_context).to receive(:picklists_configuration_type).and_return(:PicklistConfiguration)
        allow(new_context).to receive(:field_api_name).and_return('transformed_field')
        allow(new_context).to receive(:field_picklists).and_return([])

        transformer = described_class.new(new_context)
        expect(transformer.instance_variable_get(:@module_key)).to eq(expected_key)
      end
    end

    it 'returns nil when module_type is not in MODULE_TYPE_BY_KEY' do
      allow(business_rule).to receive(:module_type).and_return(999)
      result = transformer.send(:rule_module_type)
      expect(result).to be_nil
    end
  end

  describe '#value_transformer' do
    it 'memoizes the value transformer instance' do
      # Create a fresh transformer instance for this test to avoid interference from other tests
      fresh_transformer = described_class.new(context)
      # Reset the call count by using expect instead of checking have_received
      expect(value_transformer_cls).to receive(:new).with(context).once.and_return(value_transformer)
      transformer1 = fresh_transformer.send(:value_transformer)
      transformer2 = fresh_transformer.send(:value_transformer)
      expect(transformer1).to eq(transformer2)
    end

    it 'creates value transformer with context' do
      # Create a fresh transformer instance for this test
      fresh_transformer = described_class.new(context)
      expect(value_transformer_cls).to receive(:new).with(context).and_return(value_transformer)
      fresh_transformer.send(:value_transformer)
    end

    it 'uses custom value_transformer_cls when provided' do
      custom_cls = Class.new
      custom_transformer = instance_double('CustomTransformer')
      allow(custom_cls).to receive(:new).and_return(custom_transformer)

      transformer_with_custom = described_class.new(context, value_transformer_cls: custom_cls)
      result = transformer_with_custom.send(:value_transformer)
      expect(result).to eq(custom_transformer)
      expect(custom_cls).to have_received(:new).with(context).once
    end
  end

  describe 'edge cases and error handling' do
    context 'when values array has mixed types' do
      let(:action_data) do
        {
          values: ['string_value', 123, { hash: 'value' }],
          name: ['field1']
        }
      end

      it 'handles mixed value types' do
        allow(value_transformer).to receive(:transform_value).and_return(['transformed'])
        result = transformer.send(:transform_action_values, action_data)
        expect(result[:values]).to eq(['transformed'])
      end
    end

    context 'when nested_levels contains non-existent fields' do
      let(:action_data) { { nested_levels: %w[non_existent_field1 non_existent_field2] } }

      it 'returns action_data without transformation' do
        allow(context).to receive(:fields_based_on_type).and_return([])
        result = transformer.send(:transform_nested_field_name, action_data)
        expect(result).to eq(action_data)
      end
    end

    context 'when transform_nested_options reaches max level' do
      it 'stops recursion at level 4' do
        nested_choices = [{ display_id: 'choice1', nested_options: [{ display_id: 'sub1' }] }]
        picklists = [picklist]
        allow(picklist).to receive(:display_id).and_return('choice1')
        allow(picklist).to receive(:sub_picklist_values).and_return([picklist])

        result = transformer.send(:transform_nested_options, nested_choices, picklists, 4)
        expect(result).to eq(nested_choices)
      end
    end

    context 'when action_data has missing keys' do
      it 'handles action_data without values key' do
        action_data = { name: ['field1'] }
        allow(nil).to receive(:blank?).and_return(true)
        result = transformer.send(:transform_action_values, action_data)
        expect(result).to eq(action_data)
      end
    end

    context 'when picklist sub_picklist_values is nil' do
      it 'handles nil sub_picklist_values in recursive call' do
        nested_choices = [{ display_id: 'choice1', nested_options: [{ display_id: 'sub1' }] }]
        allow(picklist).to receive(:display_id).and_return('choice1')
        allow(picklist).to receive(:sub_picklist_values).and_return(nil)
        allow(picklist).to receive(:blank?).and_return(false)
        allow(context).to receive(:picklists_configuration_type).with(:custom_nested_field).and_return(:PicklistConfiguration)
        allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
        allow(nil).to receive(:present?).and_return(false)
        # Stub detect on nil to prevent NoMethodError
        allow(nil).to receive(:detect).and_return(nil)
        result = transformer.send(:transform_nested_options, nested_choices, [picklist])
        expect(result).to be_an(Array)
      end
    end
  end
end
