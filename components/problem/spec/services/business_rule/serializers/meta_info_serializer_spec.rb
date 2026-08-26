# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Services::BusinessRule::Serializers::MetaInfoSerializer, type: :service do
  let(:workspace) { double('Workspace', id: 1) }
  let(:entity) { double('Entity', workspace_id: 1) }
  let(:options) { {} }
  let(:serializer) { described_class.new(entity: entity, options: options) }

  before do
    allow(entity).to receive(:[]).and_return(nil)
    allow(entity).to receive(:[]).with('workspace_id').and_return(1)
    allow(entity).to receive(:[]).with('checkbox1').and_return(true)
    allow(entity).to receive(:[]).with('text1').and_return('text_value')
    allow(entity).to receive(:[]).with('requester_id').and_return(1)
    allow(entity).to receive(:[]).with('custom1').and_return(nil)
  end

  describe '#initialize' do
    it 'initializes with entity' do
      expect(serializer.instance_variable_get(:@entity)).to eq(entity)
    end

    it 'initializes with options' do
      expect(serializer.instance_variable_get(:@options)).to eq(options)
    end
  end

  describe '#meta_info' do
    let(:field) { double('Field', field_type: 'custom_text', name: 'custom1', is_default_field?: false, label: 'Custom Field') }

    before do
      allow(field).to receive(:[]).with(:label).and_return('Custom Field')
      allow(field).to receive(:[]).with(:field_type).and_return('custom_text')
      allow(Account.current).to receive(:all_problem_fields_from_cache).and_return([field])
      allow(Problem::Services::ConditionFilters::FieldsData::Constants).to receive(:problem_analysis_solution_fields).and_return([])
    end

    it 'returns meta info hash' do
      result = serializer.meta_info

      expect(result).to be_a(Hash)
      expect(result).to have_key(:problem)
      expect(result).to have_key(:user)
    end
  end

  describe '#populate_problem_fields' do
    let(:field) { double('Field', field_type: 'custom_text', name: 'custom1', is_default_field?: false, label: 'Custom Field') }

    before do
      allow(field).to receive(:[]).with(:label).and_return('Custom Field')
      allow(field).to receive(:[]).with(:field_type).and_return('custom_text')
      allow(Account.current).to receive(:all_problem_fields_from_cache).and_return([field])
    end

    it 'populates problem fields' do
      info = {}
      serializer.send(:populate_problem_fields, info)

      expect(info).to be_a(Hash)
    end

    it 'handles nested_child field type and assigns label' do
      nested_field = double('Field', field_type: 'nested_child', name: 'category', label: 'Category')
      allow(nested_field).to receive(:[]).with(:label).and_return('Category')
      allow(nested_field).to receive(:[]).with(:field_type).and_return('nested_child')
      allow(Account.current).to receive(:all_problem_fields_from_cache).and_return([nested_field])

      info = {}
      serializer.send(:populate_problem_fields, info)

      expect(info['category']).to be_a(Hash)
      expect(info['category'][:label]).to eq('Category')
      expect(nested_field).to have_received(:label)
    end
  end

  describe '#get_field_values' do
    it 'handles custom fields' do
      field = double('Field', field_type: 'custom_text', name: 'custom1', is_default_field?: false)
      allow(field).to receive(:[]).with(:label).and_return('Custom Field')
      allow(field).to receive(:[]).with(:field_type).and_return('custom_text')
      info = {}

      result = serializer.send(:get_field_values, field, 'custom1', info)

      expect(result).to be_a(Hash)
      expect(result[:field_type]).to eq('custom_text')
    end
  end

  describe '#custom_field_data' do
    it 'handles custom_checkbox field type' do
      field = double('Field', field_type: 'custom_checkbox', name: 'checkbox1')
      allow(field).to receive(:[]).with(:label).and_return('Checkbox Field')
      allow(field).to receive(:[]).with(:field_type).and_return('custom_checkbox')
      info = {}

      result = serializer.send(:custom_field_data, field, 'checkbox1', info)

      expect(result).to be_a(Hash)
      expect(result[:field_type]).to eq('custom_checkbox')
    end

    it 'handles other custom field types' do
      field = double('Field', field_type: 'custom_text', name: 'text1')
      allow(field).to receive(:[]).with(:label).and_return('Text Field')
      allow(field).to receive(:[]).with(:field_type).and_return('custom_text')
      info = {}

      result = serializer.send(:custom_field_data, field, 'text1', info)

      expect(result).to be_a(Hash)
      expect(result[:field_type]).to eq('custom_text')
    end
  end

  describe '#default_value' do
    it 'returns first choice value from choices_hash' do
      field = double('Field', choices_hash: { key1: 'value1', key2: 'value2' })
      allow(field).to receive(:field_type).and_return('custom_dropdown')

      result = serializer.send(:default_value, field)

      expect(result).to eq(:key1)
    end

    it 'returns nil when field_type is nested_child' do
      field = double('Field', field_type: 'nested_child', choices_hash: { key1: 'value1' })

      result = serializer.send(:default_value, field)

      expect(result).to be_nil
    end

    it 'returns nil when choices_hash is empty' do
      field = double('Field', field_type: 'custom_dropdown', choices_hash: {})
      allow(field).to receive(:field_type).and_return('custom_dropdown')

      result = serializer.send(:default_value, field)

      expect(result).to be_nil
    end
  end

  describe '#requester' do
    it 'uses requester_id as actual field name' do
      field = double('Field', name: 'requester', is_default_field?: true)
      allow(field).to receive(:[]).with(:label).and_return('Requester')
      allow(field).to receive(:[]).with(:field_type).and_return('agent')
      info = {}

      result = serializer.send(:requester, field, 'requester', info)

      expect(result).to be_a(Hash)
      expect(result[:condition_value]).to eq(1)
    end
  end

  describe '#email' do
    it 'uses User.current.email for default value' do
      field = double('Field', name: 'email', is_default_field?: true)
      allow(field).to receive(:[]).with(:label).and_return('Email')
      allow(field).to receive(:[]).with(:field_type).and_return('email')
      allow(User).to receive(:current).and_return(double(email: 'test@example.com'))
      info = {}

      result = serializer.send(:email, field, 'email', info)

      expect(result).to be_a(Hash)
    end
  end

  describe '#get_next_child_field_name' do
    it 'returns field name for given level' do
      field = double('Field', nested_levels: [{ level: 1, name: 'category' }, { level: 2, name: 'sub_category' }])

      result = serializer.send(:get_next_child_field_name, field, 2)

      expect(result).to eq('sub_category')
    end

    it 'returns nil when level is not found' do
      field = double('Field', nested_levels: [{ level: 1, name: 'category' }, { level: 2, name: 'sub_category' }])

      result = serializer.send(:get_next_child_field_name, field, 3)

      expect(result).to be_nil
    end

    it 'returns nil when nested_levels is nil' do
      field = double('Field')
      allow(field).to receive(:nested_levels).and_return(nil)

      expect { serializer.send(:get_next_child_field_name, field, 1) }.to raise_error(NoMethodError)
    end
  end

  describe '#populate_action_based_br_fields' do
    before do
      allow(Problem::Services::ConditionFilters::FieldsData::Constants).to receive(:problem_analysis_solution_fields).and_return([])
      allow(Account.current).to receive(:all_problem_fields_from_cache).and_return([])
    end

    context 'when task business rules are enabled' do
      before do
        allow(Account.current).to receive(:itsm_task_business_rule?).and_return(true)
      end

      it 'populates action-based BR fields in meta_info' do
        result = serializer.meta_info

        expect(result[:problem]).to have_key('add_task')
        expect(result[:problem]).to have_key('edit_task')
        expect(result[:problem]).to have_key('delete_task')
        expect(result[:problem]['add_task'][:disabled_br_action]).to be true
        expect(result[:problem]['edit_task'][:disabled_br_action]).to be true
        expect(result[:problem]['delete_task'][:disabled_br_action]).to be true
      end

      it 'calls populate_action_based_br_fields when itsm_task_business_rule? is true' do
        info = {}
        serializer.send(:populate_action_based_br_fields, info)

        expect(info).to have_key('add_task')
        expect(info).to have_key('edit_task')
        expect(info).to have_key('delete_task')
        expect(info['add_task'][:disabled_br_action]).to be true
      end
    end

    context 'when task business rules are disabled' do
      before do
        allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
      end

      it 'does not populate action-based BR fields' do
        result = serializer.meta_info

        expect(result[:problem]).not_to have_key('add_task')
        expect(result[:problem]).not_to have_key('edit_task')
        expect(result[:problem]).not_to have_key('delete_task')
      end
    end
  end

  describe '#populate_move_entity_ws_field' do
    before do
      allow(Problem::Services::ConditionFilters::FieldsData::Constants).to receive(:problem_analysis_solution_fields).and_return([])
      allow(Account.current).to receive(:all_problem_fields_from_cache).and_return([])
      allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
      stub_const('BusinessRules::Constants::MOVE_ENTITY_WS_FIELD', 'move_entity_ws')
    end

    it 'populates move_entity_ws field in meta_info' do
      result = serializer.meta_info

      expect(result[:problem]).to have_key('move_entity_ws')
      expect(result[:problem]['move_entity_ws'][:field_type]).to eq('move_entity_ws')
      expect(result[:problem]['move_entity_ws'][:default_field]).to be true
    end

    it 'sets the label from i18n translation' do
      allow(I18n).to receive(:t).with('js_translations.business_rules.fields.problem.move_entity_ws').and_return('Move Workspace')
      allow(I18n).to receive(:t).with(anything).and_call_original

      result = serializer.meta_info

      expect(result[:problem]['move_entity_ws'][:label]).to be_present
    end

    it 'sets the default_value to empty string' do
      result = serializer.meta_info

      expect(result[:problem]['move_entity_ws'][:default_value]).to eq('')
    end
  end
end
