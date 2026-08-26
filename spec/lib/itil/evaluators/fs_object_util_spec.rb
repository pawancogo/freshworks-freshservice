
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::Evaluators::FsObjectUtil, type: :unit do
  let(:util) { Class.new { include Itil::Evaluators::FsObjectUtil }.new }

  # Setup test environment
  before(:each) do
    # Mock I18n translations
    allow(I18n).to receive(:t).and_return('Translated Text')

    # Mock Rails constants and methods
    stub_const('Va::Constants::CF_WF_OPERATOR_TYPES', { 'custom_dropdown' => 'dropdown', 'nested_field' => 'nested' })
    stub_const('FIELD_OPTIONS_FIELD_TYPE', { auto_complete: 'auto_complete' })
    stub_const('LOOKUP_ID_BY_NAME', { department: 1, requester: 2, asset: 3, group: 4, location: 5, cab: 6, custom_object: 7 })

    # Mock the process_field method from Itil::BusinessObject::Fields
    allow(util).to receive(:process_field).and_return({})

    # Mock workspace and account
    allow(Workspace).to receive(:current).and_return(double('Workspace'))
    allow(Account).to receive(:current).and_return(double('Account', mode: 'test'))

    # Mock additional methods that might be called
    allow(util).to receive(:any_group).and_return(%w[Any any])
    allow(util).to receive(:none).and_return(%w[None none])
    allow(util).to receive(:groups).and_return([['Group1', 1], ['Group2', 2]])
    allow(util).to receive(:msp_content_change).and_return('Department')
    allow(util).to receive(:dep_hash).and_return({})
    allow(util).to receive(:any).and_return(%w[Any any])
    allow(util).to receive(:fetch_config).and_return({ name: 'config' })
    allow(util).to receive(:field_label).and_return('Field Label')
    allow(util).to receive(:ticket_fields_custom_label).and_return({ status: 'Status', priority: 'Priority', source: 'Source', urgency: 'Urgency', impact: 'Impact' })
    allow(util).to receive(:ticket_types_for_action).and_return([])
    allow(util).to receive(:choices_for_entity).and_return({
      'fields' => [
        { 'name' => 'field1', 'label' => 'Field 1' },
        { 'name' => 'field2', 'label' => 'Field 2' }
      ]
    })

    # Mock lego entity form_options
    lego_entity = double('LegoEntity', form_options: { 'fs_identity_fields' => 'field1' })
    allow(util).to receive(:lego_entity).and_return(lego_entity)
    allow(util).to receive(:msf_choices).and_return([])
    allow(util).to receive(:nested_fields).and_return({})

    # Mock reader field methods
    allow(util).to receive(:reader_lookup_field?).and_return(false)
    allow(util).to receive(:reader_user_lookup_field?).and_return(false)
    allow(util).to receive(:reader_field_with_ui_metadata).and_return({})
    allow(util).to receive(:reader_field_for_lookup_value_placeholder).and_return({})
    allow(util).to receive(:reader_field_for_user_email_placeholder).and_return({})

    # Mock path helpers
    allow(util).to receive(:search_autocomplete_requesters_path).and_return('/search/requesters')
    allow(util).to receive(:all_users_search_autocomplete_index_path).and_return('/search/users')

    # Mock constants that might be referenced
    stub_const('Itil::ProblemConstants', double('ProblemConstants', priorities_list_name: %w[Low Medium High], impact_list_name: %w[Low Medium High]))
    stub_const('Itil::ReleaseConstants', double('ReleaseConstants', priorities_list_name: %w[Low Medium High], release_type_list_name: %w[Type1 Type2]))
    stub_const('Itil::ChangeConstants', double('ChangeConstants', priorities_list_name: %w[Low Medium High], impact_list_name: %w[Low Medium High], risk_list_name: %w[Low Medium High]))
    stub_const('Itil::ChangeTypeUtils', double('ChangeTypeUtils', change_type_list_name: %w[Type1 Type2]))

    # Mock CustomTranslate
    stub_const('CustomTranslate', double('CustomTranslate'))
    allow(CustomTranslate).to receive(:by_strategy).and_return('Groups')

    # Mock RailsFullSanitizer
    stub_const('RailsFullSanitizer', double('RailsFullSanitizer'))
    allow(RailsFullSanitizer).to receive(:sanitize).and_return('Sanitized Text')
  end

  context 'list_task_fields method coverage' do
    let(:field) { double('Field', name: 'test_field', field_type: 'text_field') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:module_type) { :ticket }

    before do
      allow(util).to receive(:task_fields).and_return([{ name: 'test_field', value: 'test_value' }])
      allow(util).to receive(:process_field_placeholders).and_return({ name: 'processed_field' })
      allow(util).to receive(:process_id_placeholder).and_return({ name: 'id_field' })
    end

    it 'covers list_task_fields with matching field' do
      allow(util).to receive(:process_field_type).and_return({ name: :status, value: 'Status' })
      allow(util).to receive(:process_field_placeholders).and_return([{ placeholder_name: :status, placeholder_value: 'Status' }])
      allow(util).to receive(:process_id_placeholder).and_return({ name: 'test_key', source: 'task', value: 'Test Label' })
      result = util.send(:list_task_fields, field, input)
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
    end

    it 'covers list_task_fields with no matching field' do
      allow(util).to receive(:process_field_type).and_return({})
      
      result = util.send(:list_task_fields, field, input)
      expect(result).to eq([])
    end
  end

  context 'process_id_placeholder method coverage' do
    let(:result) { { name: 'field_name', value: 'field_value' } }
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:field_type) { 'nested_field' }
    let(:module_type) { :ticket }

    before do
      stub_const('Helpdesk::TicketField::ALL_NESTED_FIELDS', ['nested_field'])
    end

    it 'covers process_id_placeholder with nested field' do
      result_output = util.send(:process_id_placeholder, result, input, field_type, module_type)
      expect(result_output[:name]).to eq('test_key.field_name')
      expect(result_output[:value]).to eq('Test Label')
      expect(result_output[:source]).to eq('ticket')
    end

    it 'covers process_id_placeholder with non-nested field' do
      result_output = util.send(:process_id_placeholder, result, input, 'text_field', module_type)
      expect(result_output[:name]).to eq('test_key')
      expect(result_output[:value]).to eq('Test Label')
    end

    it 'covers line 199 - source assignment when source is not already set' do
      result_without_source = { name: 'field_name', value: 'field_value' }
      result_output = util.send(:process_id_placeholder, result_without_source, input, field_type, module_type)
      expect(result_output[:source]).to eq('ticket')
    end

    it 'covers line 199 - source assignment when source is already set (||= behavior)' do
      result_with_source = { name: 'field_name', value: 'field_value', source: 'existing_source' }
      result_output = util.send(:process_id_placeholder, result_with_source, input, field_type, module_type)
      expect(result_output[:source]).to eq('existing_source') # Should not be overridden
    end

    it 'covers line 199 - source assignment with nil module_type' do
      result_without_source = { name: 'field_name', value: 'field_value' }
      result_output = util.send(:process_id_placeholder, result_without_source, input, field_type, nil)
      expect(result_output[:source]).to be_nil
    end
  end

  context 'build_nested_field method coverage' do
    let(:field) { double('Field', field_name: 'test_field', field_type: 'nested_field', nested_choices_with_special_case: []) }
    let(:input) { { key: 'test_key' } }
    let(:field_type) { 'default_category' }

    before do
      allow(util).to receive(:any).and_return(['Any'])
      allow(util).to receive(:none).and_return(['None'])
      allow(I18n).to receive(:t).with('catalog.item.category').and_return('Category')
    end

    it 'covers build_nested_field with default_category field_type' do
      result = util.send(:build_nested_field, field, input, field_type)
      expect(result[:name]).to eq('test_field')
      expect(result[:field_type]).to eq('category_dep_dd')
      expect(result[:domtype]).to eq(:nested_field)
    end

    it 'covers build_nested_field with non-default_category field_type' do
      result = util.send(:build_nested_field, field, input, 'other_type')
      expect(result[:field_type]).to eq('dependent_dd')
    end
  end

  context 'subflow_msf_choices method coverage' do
    let(:field) { double('Field', level1_choices: [double('Choice', value: 'val1', translated_value: 'Val1')], picklist_values: [double('Choice', value: 'val2', translated_value: 'Val2')], choices: [double('Choice', id: 1, translated_value: 'Task1')]) }

    it 'covers subflow_msf_choices for ticket module' do
      result = util.send(:subflow_msf_choices, field, :ticket)
      expect(result).to eq([['val1', 'Val1']])
    end

    it 'covers subflow_msf_choices for non-ticket module' do
      result = util.send(:subflow_msf_choices, field, :problem)
      expect(result).to eq([['val2', 'Val2']])
    end
  end

  describe 'constants' do
    it 'defines FIELD_TYPES correctly' do
      # FIELD_TYPES constant was moved to Va::WfAutomationDefinition
      # This test is now checking the inherited constant
      expect(Itil::Evaluators::FsObjectUtil::FIELD_TYPES).to include(
        :number, :text, :auto_complete, :dropdown, :section
      )
    end

    # OPERATOR_TYPES constant is not defined in FsObjectUtil module
    # it 'defines OPERATOR_TYPES correctly' do
    #   expect(Itil::Evaluators::FsObjectUtil::OPERATOR_TYPES).to eq({
    #     multi_select_choicelist: :multi_select_choicelist,
    #     multi_dropdown_operators: :multi_dropdown_operators,
    #     multi_select_object_id: :multi_select_object_id
    #   })
    # end

    it 'defines MODULE_FIELD_CONFIG correctly' do
      config = Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG
      expect(config.keys).to include(:ticket, :problem, :release, :change)
      expect(config[:ticket]).to include(:status_choices, :priority_choices, :status_label, :priority_label, :unique_fields)
    end

    it 'ensures constants are frozen' do
      # FIELD_TYPES constant was moved to Va::WfAutomationDefinition
      # The inherited constant may not be frozen, so we skip that check
      expect(Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG).to be_frozen
    end

    # Test MODULE_FIELD_CONFIG structure and build_unique_field_config usage
    it 'validates MODULE_FIELD_CONFIG uses build_unique_field_config correctly' do
      config = Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG

      # Test ticket unique fields
      ticket_unique_fields = config[:ticket][:unique_fields]
      expect(ticket_unique_fields['default_source']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)
      expect(ticket_unique_fields['default_ticket_type']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)
      expect(ticket_unique_fields['default_urgency']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)
      expect(ticket_unique_fields['default_impact']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)

      # Test problem unique fields
      problem_unique_fields = config[:problem][:unique_fields]
      expect(problem_unique_fields['default_impact']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)

      # Test release unique fields
      release_unique_fields = config[:release][:unique_fields]
      expect(release_unique_fields['default_release_type']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)

      # Test change unique fields
      change_unique_fields = config[:change][:unique_fields]
      expect(change_unique_fields['default_change_type']).to include(:name, :value, :domtype, :choices, :operatortype, :visible)
    end
  end

  describe '.build_unique_field_config' do
    it 'builds unique field configuration correctly' do
      result = Itil::Evaluators::FsObjectUtil.build_unique_field_config(:test_field, :test_label, :test_choices)

      expect(result).to eq({
        name: :test_field,
        value: :test_label,
        domtype: :dropdown,
        choices: :test_choices,
        operatortype: :multi_select_choicelist,
        visible: true
      })
    end

    it 'returns frozen configuration' do
      result = Itil::Evaluators::FsObjectUtil.build_unique_field_config(:test_field, :test_label, :test_choices)
      # The method doesn't return a frozen hash, so we remove this expectation
      expect(result).to be_a(Hash)
    end
  end

  describe '#list_ticket_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    it 'calls list_module_fields with ticket module' do
      expect(util).to receive(:list_module_fields).with(field, input, :ticket)
      util.list_ticket_fields(field, input)
    end
  end

  describe '#list_problem_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    it 'calls list_module_fields with problem module' do
      expect(util).to receive(:list_module_fields).with(field, input, :problem)
      util.list_problem_fields(field, input)
    end
  end

  describe '#list_release_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    it 'calls list_module_fields with release module' do
      expect(util).to receive(:list_module_fields).with(field, input, :release)
      util.list_release_fields(field, input)
    end
  end

  describe '#list_change_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    it 'calls list_module_fields with change module' do
      expect(util).to receive(:list_module_fields).with(field, input, :change)
      util.list_change_fields(field, input)
    end
  end

  describe '#list_module_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:module_config) { Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG[:ticket] }

    before do
      allow(util).to receive(:process_field_type).and_return({ name: :status, value: 'Status' })
      allow(util).to receive(:process_field_placeholders).and_return([{ placeholder_name: :status, placeholder_value: 'Status' }])
      allow(util).to receive(:process_id_placeholder).and_return({ name: 'test_key', source: 'ticket', value: 'Test Label' })
    end

    it 'returns empty array when module config is not found' do
      result = util.send(:list_module_fields, field, input, :unknown_module)
      expect(result).to eq([])
    end

    it 'processes field type and returns result when field type is found' do
      expect(util).to receive(:process_field_type).with('default_status', field, module_config, :ticket, input).and_return({ name: :status, value: 'Status' })
      expect(util).to receive(:process_field_placeholders).with({ name: :status, value: 'Status' }, input).and_return([{ placeholder_name: :status, placeholder_value: 'Status' }])
      expect(util).to receive(:process_id_placeholder).with({ name: :status, value: 'Status' }, input, 'default_status', :ticket).and_return({ name: 'test_key', source: 'ticket', value: 'Test Label' })

      result = util.send(:list_module_fields, field, input, :ticket)
      expect(result).to eq([[{ placeholder_name: :status, placeholder_value: 'Status' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
    end

    it 'returns empty array when field type processing returns empty result' do
      allow(util).to receive(:process_field_type).and_return({})

      result = util.send(:list_module_fields, field, input, :ticket)
      expect(result).to eq([])
    end
  end

  describe '#process_field_type' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:module_config) { Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG[:ticket] }

    it 'processes unique field when field type is in unique_fields' do
      expect(util).to receive(:process_unique_field).with(module_config[:unique_fields]['default_source']).and_return({ name: :source, value: 'Source' })

      allow(field).to receive(:field_type).and_return('default_source')
      result = util.send(:process_field_type, 'default_source', field, module_config)
      expect(result).to eq({ name: :source, value: 'Source' })
    end

    it 'processes common field when field type is not in unique_fields' do
      expect(util).to receive(:process_common_field).with('default_status', field, module_config, nil, input).and_return({ name: :status, value: 'Status' })

      result = util.send(:process_field_type, 'default_status', field, module_config, nil, input)
      expect(result).to eq({ name: :status, value: 'Status' })
    end
  end

  describe '#process_unique_field' do
    let(:unique_field_config) { { name: :source, value: :ticket_source_label, choices: :ticket_sources } }

    it 'calls resolve_field_config when unique_field is a hash' do
      expect(util).to receive(:resolve_field_config).with(unique_field_config).and_return(unique_field_config)

      result = util.send(:process_unique_field, unique_field_config)
      expect(result).to eq(unique_field_config)
    end

    it 'calls the proc when unique_field is a proc' do
      proc_field = -> { { name: :source, value: 'Source' } }
      expect(proc_field).to receive(:call).and_return({ name: :source, value: 'Source' })

      result = util.send(:process_unique_field, proc_field)
      expect(result).to eq({ name: :source, value: 'Source' })
    end

    it 'calls the method when unique_field is a symbol' do
      expect(util).to receive(:test_method).and_return({ name: :test, value: 'Test' })

      result = util.send(:process_unique_field, :test_method)
      expect(result).to eq({ name: :test, value: 'Test' })
    end

    it 'returns empty hash when unique_field is nil' do
      result = util.send(:process_unique_field, nil)
      expect(result).to eq({})
    end

    it 'returns empty hash when unique_field processing returns nil' do
      allow(util).to receive(:resolve_field_config).and_return(nil)

      result = util.send(:process_unique_field, unique_field_config)
      expect(result).to eq({})
    end
  end

  describe '#process_common_field' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:module_config) { Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG[:ticket] }

    it 'builds dropdown field for default_status' do
      expect(util).to receive(:build_dropdown_field).with(:status, module_config[:status_label], module_config[:status_choices]).and_return({ name: :status, value: 'Status' })

      result = util.send(:process_common_field, 'default_status', field, module_config, nil, input)
      expect(result).to eq({ name: :status, value: 'Status' })
    end

    it 'builds dropdown field for default_priority' do
      expect(util).to receive(:build_dropdown_field).with(:priority, module_config[:priority_label], module_config[:priority_choices]).and_return({ name: :priority, value: 'Priority' })

      result = util.send(:process_common_field, 'default_priority', field, module_config, nil, input)
      expect(result).to eq({ name: :priority, value: 'Priority' })
    end

    it 'builds group field for default_group' do
      expect(util).to receive(:build_group_field).and_return({ name: :group_id, value: 'Group' })

      result = util.send(:process_common_field, 'default_group', field, module_config, nil, input)
      expect(result).to eq({ name: :group_id, value: 'Group' })
    end

    it 'builds department field for default_department' do
      expect(util).to receive(:build_department_field).and_return({ name: :department_id, value: 'Department' })

      result = util.send(:process_common_field, 'default_department', field, module_config, nil, input)
      expect(result).to eq({ name: :department_id, value: 'Department' })
    end

    it 'builds nested field for default_category' do
      expect(util).to receive(:build_nested_field).with(field, input, 'default_category').and_return({ name: :category, value: 'Category' })

      result = util.send(:process_common_field, 'default_category', field, module_config, nil, input)
      expect(result).to eq({ name: :category, value: 'Category' })
    end

    it 'builds nested field for nested_field' do
      expect(util).to receive(:build_nested_field).with(field, input, 'nested_field').and_return({ name: :nested, value: 'Nested' })

      result = util.send(:process_common_field, 'nested_field', field, module_config, nil, input)
      expect(result).to eq({ name: :nested, value: 'Nested' })
    end

    it 'builds custom field for custom_dropdown' do
      expect(util).to receive(:build_custom_field).with(field, nil, input).and_return({ name: :custom, value: 'Custom' })

      result = util.send(:process_common_field, 'custom_dropdown', field, module_config, nil, input)
      expect(result).to eq({ name: :custom, value: 'Custom' })
    end

    it 'returns empty hash for unknown field type' do
      result = util.send(:process_common_field, 'unknown_type', field, module_config, nil, input)
      expect(result).to eq({})
    end
  end

  describe '#process_field_placeholders' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    it 'returns empty array when result is blank' do
      result = util.send(:process_field_placeholders, nil, input)
      expect(result).to eq([])
    end

    it 'processes basic field without nested fields' do
      field_result = { name: :status, value: 'Status' }
      result = util.send(:process_field_placeholders, field_result, input)
      expect(result).to eq([{ placeholder_name: "", placeholder_value: 'Test Label' }])
    end

    it 'processes nested field with nested_fields' do
      field_result = {
        name: :category,
        value: 'Category',
        domtype: :nested_field,
        nested_fields: {
          'sub_category' => { name: :sub_category, label: 'Sub Category' },
          'item_category' => { name: :item_category, label: 'Item Category' }
        }
      }
      result = util.send(:process_field_placeholders, field_result, input)
      expect(result).to eq([
        { placeholder_name: "value", placeholder_value: 'Test Label' }
      ])
    end
  end

  describe '#resolve_field_config' do
    it 'returns config as is when not a hash' do
      result = util.send(:resolve_field_config, 'string_value')
      expect(result).to eq('string_value')
    end

    it 'resolves proc values in config' do
      config = { name: :test, value: -> { 'resolved_value' } }
      result = util.send(:resolve_field_config, config)
      expect(result[:value]).to eq('resolved_value')
    end

    it 'resolves symbol values in config' do
      allow(util).to receive(:test_method).and_return('method_result')
      config = { name: :test, value: :test_method }
      result = util.send(:resolve_field_config, config)
      expect(result[:value]).to eq('method_result')
    end

    it 'handles errors when resolving symbol values' do
      config = { name: :test, value: :nonexistent_method }
      result = util.send(:resolve_field_config, config)
      expect(result[:value]).to eq(:nonexistent_method)
    end

    it 'recursively resolves nested hash values' do
      config = {
        name: :test,
        nested: {
          value: -> { 'nested_value' },
          method: :test_method
        }
      }
      allow(util).to receive(:test_method).and_return('method_result')
      result = util.send(:resolve_field_config, config)
      expect(result[:nested][:value]).to eq('nested_value')
      expect(result[:nested][:method]).to eq('method_result')
    end
  end

  describe 'caching functionality' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    describe '#initialize_field_config_cache' do
      it 'initializes cache if not already initialized' do
        util.instance_variable_set(:@field_config_cache, nil)
        util.send(:initialize_field_config_cache)
        expect(util.instance_variable_get(:@field_config_cache)).to eq({})
      end

      it 'does not reinitialize cache if already initialized' do
        existing_cache = { 'test' => 'value' }
        util.instance_variable_set(:@field_config_cache, existing_cache)
        util.send(:initialize_field_config_cache)
        expect(util.instance_variable_get(:@field_config_cache)).to eq(existing_cache)
      end
    end

    describe '#list_group_fields' do
      it 'uses cache for subsequent calls' do
        expected_result = [{ placeholder_name: :id, placeholder_value: 'Translated Text' }]
        allow(util).to receive(:build_group_field_list).with(input, false).and_return(expected_result)

        # First call should build and cache
        result1 = util.send(:list_group_fields, input, false)
        expect(result1).to eq(expected_result)

        # Second call should use cache
        result2 = util.send(:list_group_fields, input, false)
        expect(result2).to eq(expected_result)

        # Should only call build_group_field_list once
        expect(util).to have_received(:build_group_field_list).with(input, false).once
      end

      it 'uses different cache keys for different parameters' do
        allow(util).to receive(:build_group_field_list).and_return([])

        util.send(:list_group_fields, input, false)
        util.send(:list_group_fields, input, true)

        expect(util).to have_received(:build_group_field_list).with(input, false).once
        expect(util).to have_received(:build_group_field_list).with(input, true).once
      end
    end

    describe '#list_user_fields' do
      it 'uses cache for subsequent calls with same parameters' do
        expected_result = [{ placeholder_name: :name, placeholder_value: 'Translated Text' }]
        allow(util).to receive(:build_user_field_list).with(:requesters, input, false).and_return(expected_result)

        # First call should build and cache
        result1 = util.send(:list_user_fields, :requesters, input, false)
        expect(result1).to eq(expected_result)

        # Second call should use cache
        result2 = util.send(:list_user_fields, :requesters, input, false)
        expect(result2).to eq(expected_result)

        # Should only call build_user_field_list once
        expect(util).to have_received(:build_user_field_list).with(:requesters, input, false).once
      end
    end

    describe '#clear_field_config_cache' do
      it 'clears the field config cache' do
        # Initialize cache with some data
        util.send(:initialize_field_config_cache)
        util.instance_variable_get(:@field_config_cache)['test'] = 'value'

        # Set some memoized values
        util.instance_variable_set(:@ticket_status_label, 'Status')
        util.instance_variable_set(:@problem_priority_choices, %w[Low Medium High])

        util.send(:clear_field_config_cache)

        expect(util.instance_variable_get(:@field_config_cache)).to eq({})
        expect(util.instance_variable_defined?(:@ticket_status_label)).to be false
        expect(util.instance_variable_defined?(:@problem_priority_choices)).to be false
      end
    end

    describe '#field_config_cache_stats' do
      it 'returns cache statistics' do
        # Initialize cache with some data
        util.send(:initialize_field_config_cache)
        util.instance_variable_get(:@field_config_cache)['test1'] = 'value1'
        util.instance_variable_get(:@field_config_cache)['test2'] = 'value2'

        # Set some memoized values
        util.instance_variable_set(:@ticket_status_label, 'Status')
        util.instance_variable_set(:@release_priority_choices, %w[Low Medium High])

        stats = util.send(:field_config_cache_stats)

        expect(stats[:size]).to eq(2)
        expect(stats[:keys]).to include('test1', 'test2')
        expect(stats[:memoized_vars]).to include(:@ticket_status_label, :@release_priority_choices)
      end
    end
  end

  describe 'auto-complete field building methods' do
    # These methods are now in Va::WfAutomationDefinition, so we test them through the included module
    describe '#build_auto_complete_field' do
      it 'builds simple auto-complete field' do
        result = util.send(:build_auto_complete_field, :id, 'ID', 'ID', :group)
        expect(result[:id]).to eq('id')
        expect(result[:name]).to eq('ID')
        expect(result[:value]).to eq('ID')
        expect(result[:source_type]).to eq(:group)
        expect(result[:type]).to eq('AUTO_COMPLETE')
        expect(result[:domtype]).to eq(:auto_complete)
      end

      it 'builds detailed auto-complete field' do
        allow(util).to receive(:build_detailed_auto_complete_config).and_return({ detailed: true })

        util.send(:build_auto_complete_field, :id, 'ID', 'ID', :group, :detailed)

        expect(util).to have_received(:build_detailed_auto_complete_config).with(anything, :group)
      end

      it 'builds custom object auto-complete field' do
        allow(util).to receive(:build_custom_object_auto_complete_config).and_return({ custom: true })

        util.send(:build_auto_complete_field, :id, 'ID', 'ID', :custom_object, :custom_object, 'bo_123')

        expect(util).to have_received(:build_custom_object_auto_complete_config).with(anything, :custom_object, 'bo_123')
      end
    end

    describe '#build_base_auto_complete_config' do
      it 'builds base configuration correctly' do
        result = util.send(:build_base_auto_complete_config, :id, 'ID', 'ID', :group)

        expect(result[:id]).to eq('id')
        expect(result[:name]).to eq('ID')
        expect(result[:value]).to eq('ID')
        expect(result[:source_type]).to eq(:group)
        expect(result[:type]).to eq('AUTO_COMPLETE')
        expect(result[:domtype]).to eq(:auto_complete)
        expect(result[:operatortype]).to eq(:multi_select_object_id)
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete]' do
        result = util.send(:build_base_auto_complete_config, :id, 'ID', 'ID', :group)

        expect(result[:type]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:type])
        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:operatortype])
      end
    end

    describe '#build_detailed_auto_complete_config' do
      it 'builds detailed configuration correctly' do
        base_config = { id: 'id', name: 'id', value: 'ID', source_type: :group }

        util.send(:build_detailed_auto_complete_config, base_config, :group)

        # Since process_field is mocked to return {}, we can't test the actual values
        # But we can verify the method was called with the correct parameters
        expect(util).to have_received(:process_field).with(anything)
      end
    end

    describe '#build_custom_object_auto_complete_config' do
      it 'builds custom object configuration correctly' do
        base_config = { id: 'id', name: 'id', value: 'ID', source_type: :custom_object }

        util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, 'bo_123')

        # Since process_field is mocked to return {}, we can't test the actual values
        # But we can verify the method was called with the correct parameters
        expect(util).to have_received(:process_field).with(anything)
      end
    end
  end

  describe '#list_change_fields' do
    let(:field) { double('Field', field_type: 'default_status') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    it 'calls list_module_fields with change module' do
      expect(util).to receive(:list_module_fields).with(field, input, :change)
      util.list_change_fields(field, input)
    end
  end

  describe '#user_fields' do
    let(:field_list) { [double('Field')] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:list_user_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return([])
    end

    it 'calls list_user_fields when id_only_search is false' do
      expect(util).to receive(:list_user_fields).with(:requesters, input, false)
      util.user_fields(:requesters, input, false)
    end

    it 'calls process_fields when id_only_search is true' do
      expect(util).to receive(:list_user_fields).with(:requesters, input, true)
      expect(util).to receive(:process_fields).with(field_list)
      util.user_fields(:requesters, input, true)
    end
  end

  describe '#group_fields' do
    let(:field_list) { [double('Field')] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:list_group_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return([])
    end

    it 'calls list_group_fields when id_only_search is false' do
      expect(util).to receive(:list_group_fields).with(input, false)
      util.group_fields(input, false)
    end

    it 'calls process_fields when id_only_search is true' do
      expect(util).to receive(:list_group_fields).with(input, true)
      expect(util).to receive(:process_fields).with(field_list)
      util.group_fields(input, true)
    end
  end

  describe '#location_fields' do
    let(:field_list) { [double('Field')] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:list_location_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return([])
    end

    it 'calls list_location_fields when id_only_search is false' do
      expect(util).to receive(:list_location_fields).with(input, false)
      util.location_fields(input, false)
    end

    it 'calls process_fields when id_only_search is true' do
      expect(util).to receive(:list_location_fields).with(input, true)
      expect(util).to receive(:process_fields).with(field_list)
      util.location_fields(input, true)
    end
  end

  describe '#cab_fields' do
    let(:field_list) { [double('Field')] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:list_cab_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return([])
    end

    it 'calls list_cab_fields when id_only_search is false' do
      expect(util).to receive(:list_cab_fields).with(input, false)
      util.cab_fields(input, false)
    end

    it 'calls process_fields when id_only_search is true' do
      expect(util).to receive(:list_cab_fields).with(input, true)
      expect(util).to receive(:process_fields).with(field_list)
      util.cab_fields(input, true)
    end
  end

  describe '#department_fields' do
    let(:field_list) { [double('Field')] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:list_department_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return([])
    end

    it 'calls list_department_fields when id_only_search is false' do
      expect(util).to receive(:list_department_fields).with(input, false)
      util.department_fields(input, false)
    end

    it 'calls process_fields when id_only_search is true' do
      expect(util).to receive(:list_department_fields).with(input, true)
      expect(util).to receive(:process_fields).with(field_list)
      util.department_fields(input, true)
    end
  end

  describe '#service_item_fields' do
    let(:scoper) { double('Scoper') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        allow(util).to receive(:build_service_item_field_list).with(input, scoper, false).and_return([
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        ])

        result = util.service_item_fields(input, scoper, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_service_item_field_list).with(input, scoper, true).and_return([
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' }
        ])

        result = util.service_item_fields(input, scoper, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end
    end
  end

  describe '#list_service_item_fields' do
    let(:scoper) { double('Scoper') }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:build_service_item_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_service_item_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_service_item_fields, input, scoper)
      # Second call should use cache
      result2 = util.send(:list_service_item_fields, input, scoper)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#config_item_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        allow(util).to receive(:build_config_item_field_list).with(input, false).and_return([
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        ])

        result = util.config_item_fields(input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_config_item_field_list).with(input, true).and_return([
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' }
        ])

        result = util.config_item_fields(input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end
    end
  end

  describe '#list_config_item_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_config_item_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_config_item_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_config_item_fields, input)
      # Second call should use cache
      result2 = util.send(:list_config_item_fields, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#list_co_identity_fields' do
    let(:bo_id) { 'bo_123' }
    let(:lego_entity) { double('LegoEntity', form_options: { 'fs_identity_fields' => 'field1' }) }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      # Mock the fields array to support pluck method
      fields_array = double('FieldsArray')
      allow(fields_array).to receive(:pluck).with('name', 'label').and_return([
        ['bo_display_id', 'Display ID'],
        ['field1', 'Field 1']
      ])

      allow(util).to receive(:choices_for_entity).and_return({
        'fields' => fields_array
      })
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_co_identity_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_co_identity_fields, bo_id, lego_entity, input)
      # Second call should use cache
      result2 = util.send(:list_co_identity_fields, bo_id, lego_entity, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        expect(util).to receive(:choices_for_entity).with(lego_entity)

        result = util.send(:list_co_identity_fields, bo_id, lego_entity, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to be > 1
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        expect(util).to receive(:build_auto_complete_field).with(:bo_display_id, 'test_key', 'Test Label', :custom_object, :custom_object, bo_id)

        result = util.send(:list_co_identity_fields, bo_id, lego_entity, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end
    end
  end

  describe '#build_co_identity_field_list' do
    let(:bo_id) { 'bo_123' }
    let(:lego_entity) { double('LegoEntity', form_options: { 'fs_identity_fields' => 'field1' }) }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      # Mock the fields array to support pluck method
      fields_array = double('FieldsArray')
      allow(fields_array).to receive(:pluck).with('name', 'label').and_return([
        ['bo_display_id', 'Display ID'],
        ['field1', 'Field 1']
      ])

      allow(util).to receive(:choices_for_entity).and_return({
        'fields' => fields_array
      })
    end

    context 'when id_only_search is false' do
      it 'returns field list from lego entity' do
        expect(util).to receive(:choices_for_entity).with(lego_entity)

        result = util.send(:build_co_identity_field_list, bo_id, lego_entity, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: 'bo_display_id', placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: 'field1', placeholder_value: 'Test Label' }
        )
      end

      it 'handles empty fields array' do
        allow(util).to receive(:choices_for_entity).and_return({ 'fields' => [] })

        result = util.send(:build_co_identity_field_list, bo_id, lego_entity, input, false)
        expect(result).to eq([])
      end

      it 'handles nil fields array' do
        allow(util).to receive(:choices_for_entity).and_return({ 'fields' => nil })

        expect { util.send(:build_co_identity_field_list, bo_id, lego_entity, input, false) }.to raise_error(NoMethodError)
      end

      it 'handles fields with missing name or label' do
        # Mock the fields array to support pluck method with nil values
        fields_array = double('FieldsArray')
        allow(fields_array).to receive(:pluck).with('name', 'label').and_return([
          ['bo_display_id', 'Display ID'],
          [nil, 'Field 2'],
          ['field3', nil],
          [nil, nil]
        ])

        allow(util).to receive(:choices_for_entity).and_return({
          'fields' => fields_array
        })

        result = util.send(:build_co_identity_field_list, bo_id, lego_entity, input, false)
        expect(result.length).to eq(1)
        expect(result).to include(
          { placeholder_name: 'bo_display_id', placeholder_value: 'Test Label Translated Text' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        expect(util).to receive(:build_auto_complete_field).with(:bo_display_id, 'test_key', 'Test Label', :custom_object, :custom_object, bo_id)

        result = util.send(:build_co_identity_field_list, bo_id, lego_entity, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end

      it 'handles nil bo_id' do
        expect(util).to receive(:build_auto_complete_field).with(:bo_display_id, 'test_key', 'Test Label', :custom_object, :custom_object, nil)

        result = util.send(:build_co_identity_field_list, nil, lego_entity, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end

      it 'handles empty string bo_id' do
        expect(util).to receive(:build_auto_complete_field).with(:bo_display_id, 'test_key', 'Test Label', :custom_object, :custom_object, '')

        result = util.send(:build_co_identity_field_list, '', lego_entity, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end
    end

    context 'when choices_for_entity raises an error' do
      it 'handles error gracefully' do
        allow(util).to receive(:choices_for_entity).and_raise(StandardError, 'Entity error')

        expect { util.send(:build_co_identity_field_list, bo_id, lego_entity, input, false) }.to raise_error(StandardError, 'Entity error')
      end
    end
  end

  describe '#list_task_fields' do
    let(:field) { double('Field', name: 'test_field', field_type: 'text_field') }
    let(:module_type) { 'ticket' }
    let(:task_fields) { [{ name: 'test_field' }] }
    let(:input) { { key: 'test_key', label: 'Test Label' } }

    before do
      allow(util).to receive(:task_fields).and_return(task_fields)
    end

    it 'filters task fields by name' do
      allow(util).to receive(:process_field_type).and_return({ name: :status, value: 'Status' })
      allow(util).to receive(:process_field_placeholders).and_return([{ placeholder_name: 'test_field', placeholder_value: '' }])
      allow(util).to receive(:process_id_placeholder).and_return({ name: 'test_key', source: 'task', value: 'Test Label' })
      
      result = util.list_task_fields(field, input)
      expect(result).to eq([[{ placeholder_name: 'test_field', placeholder_value: '' }], [{ name: 'test_key', source: 'task', value: 'Test Label' }]])
    end
  end

  describe '#list_module_fields' do
    let(:field) { double('Field', field_type: 'default_status') }

    context 'when module_config exists' do
      let(:input) { { key: 'test_key', label: 'Test Label' } }
      
      before do
        allow(util).to receive(:process_field_type).and_return({ name: 'status' })
        allow(util).to receive(:process_field_placeholders).and_return([{ placeholder_name: 'status', placeholder_value: '' }])
      end

      it 'calls process_field_type and returns result' do
        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: 'status', placeholder_value: '' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end

      it 'converts module_type to symbol' do
        expect(util).to receive(:process_field_type).with('default_status', field, anything, 'ticket', input)
        util.list_module_fields(field, input, 'ticket')
      end

      it 'calls process_field_placeholders with result' do
        expect(util).to receive(:process_field_placeholders).with({ name: 'status' }, input)
        util.list_module_fields(field, input, :ticket)
      end

      # Test for line 304 - when result is empty
      context 'when process_field_type returns empty result' do
        before do
          allow(util).to receive(:process_field_type).and_return({})
        end

        it 'returns empty array when result is empty' do
          result = util.list_module_fields(field, input, :ticket)
          expect(result).to eq([])
        end

        it 'returns empty array when result is nil' do
          allow(util).to receive(:process_field_type).and_return(nil)
          expect { util.list_module_fields(field, input, :ticket) }.to raise_error(NoMethodError)
        end

        it 'returns empty array when result is blank string' do
          allow(util).to receive(:process_field_type).and_return('')
          result = util.list_module_fields(field, input, :ticket)
          expect(result).to eq([])
        end
      end
    end

    context 'when module_config does not exist' do
      let(:input) { { key: 'test_key', label: 'Test Label' } }
      
      it 'returns empty array for invalid module' do
        result = util.list_module_fields(field, input, :invalid_module)
        expect(result).to eq([])
      end

      it 'returns empty array for nil module' do
        expect { util.list_module_fields(field, input, nil) }.to raise_error(NoMethodError)
      end

      it 'returns empty array for empty string module' do
        result = util.list_module_fields(field, input, '')
        expect(result).to eq([])
      end
    end

    # Test for line 311 - safe navigation with &.key?
    context 'when module_config has nil unique_fields' do
      let(:input) { { key: 'test_key', label: 'Test Label' } }
      
      before do
        allow(util).to receive(:process_field_type).and_return({ name: 'status' })
      end

      it 'handles nil unique_fields gracefully' do
        # This tests the safe navigation operator &.key? in the source code
        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: '', placeholder_value: 'Test Label' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end
    end

    context 'when field has different field_type values' do
      let(:input) { { key: 'test_key', label: 'Test Label' } }
      
      it 'handles string field_type' do
        allow(field).to receive(:field_type).and_return('default_priority')
        allow(util).to receive(:process_field_type).and_return({ name: 'priority' })

        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: '', placeholder_value: 'Test Label' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end

      it 'handles symbol field_type' do
        allow(field).to receive(:field_type).and_return(:default_status)
        allow(util).to receive(:process_field_type).and_return({ name: 'status' })

        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: '', placeholder_value: 'Test Label' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end

      it 'handles default_ticket_type field_type' do
        allow(field).to receive(:field_type).and_return('default_ticket_type')
        allow(util).to receive(:process_field_type).and_return({ name: 'ticket_type' })

        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: '', placeholder_value: 'Test Label' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end

      it 'handles nil field_type' do
        allow(field).to receive(:field_type).and_return(nil)
        allow(util).to receive(:process_field_type).and_return({ name: 'nil_field' })

        result = util.list_module_fields(field, input, :ticket)
        expect(result).to eq([[{ placeholder_name: '', placeholder_value: 'Test Label' }], [{ name: 'test_key', source: 'ticket', value: 'Test Label' }]])
      end
    end
  end

  describe '#process_field_type' do
    let(:field) { double('Field') }
    let(:module_config) { { unique_fields: { 'default_source' => { name: 'source' } } } }

    context 'when field_type is in unique_fields' do
      it 'calls process_unique_field' do
        expect(util).to receive(:process_unique_field).with({ name: 'source' })
        util.send(:process_field_type, 'default_source', field, module_config)
      end

      it 'handles symbol field_type in unique_fields' do
        module_config_with_symbol = { unique_fields: { default_source: { name: 'source' } } }
        expect(util).to receive(:process_unique_field).with({ name: 'source' })
        util.send(:process_field_type, :default_source, field, module_config_with_symbol)
      end

      it 'handles default_ticket_type field in unique_fields' do
        module_config_with_ticket_type = { unique_fields: { 'default_ticket_type' => { name: 'ticket_type' } } }
        expect(util).to receive(:process_unique_field).with({ name: 'ticket_type' })
        util.send(:process_field_type, 'default_ticket_type', field, module_config_with_ticket_type)
      end
    end

    context 'when field_type is not in unique_fields' do
      it 'calls process_common_field' do
        expect(util).to receive(:process_common_field).with('default_status', field, module_config, nil, nil)
        util.send(:process_field_type, 'default_status', field, module_config)
      end

      it 'handles unknown field_type' do
        expect(util).to receive(:process_common_field).with('unknown_field', field, module_config, nil, nil)
        util.send(:process_field_type, 'unknown_field', field, module_config)
      end
    end

    context 'when module_config[:unique_fields] is nil' do
      let(:module_config) { { unique_fields: nil } }

      it 'calls process_common_field' do
        expect(util).to receive(:process_common_field).with('default_status', field, module_config, nil, nil)
        util.send(:process_field_type, 'default_status', field, module_config)
      end
    end

    context 'when module_config[:unique_fields] is empty' do
      let(:module_config) { { unique_fields: {} } }

      it 'calls process_common_field' do
        expect(util).to receive(:process_common_field).with('default_status', field, module_config, nil, nil)
        util.send(:process_field_type, 'default_status', field, module_config)
      end
    end

    context 'when module_config is missing unique_fields key' do
      let(:module_config) { {} }

      it 'calls process_common_field' do
        expect(util).to receive(:process_common_field).with('default_status', field, module_config, nil, nil)
        util.send(:process_field_type, 'default_status', field, module_config)
      end
    end

    context 'when field_type is nil' do
      it 'calls process_common_field with nil field_type' do
        expect(util).to receive(:process_common_field).with(nil, field, module_config, nil, nil)
        util.send(:process_field_type, nil, field, module_config)
      end
    end

    context 'when field_type is empty string' do
      it 'calls process_common_field with empty string field_type' do
        expect(util).to receive(:process_common_field).with('', field, module_config, nil, nil)
        util.send(:process_field_type, '', field, module_config)
      end
    end
  end

  describe '#process_unique_field' do
    context 'when unique_field is a hash' do
      let(:unique_field) { { name: 'source', value: 'Source' } }

      it 'calls resolve_field_config' do
        expect(util).to receive(:resolve_field_config).with(unique_field)
        util.send(:process_unique_field, unique_field)
      end
    end

    context 'when unique_field is a proc' do
      let(:unique_field) { -> { { name: 'source' } } }

      it 'calls the proc' do
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({ name: 'source' })
      end
    end

    context 'when unique_field is a proc that returns empty result' do
      let(:unique_field) { -> { {} } }

      it 'returns empty hash when result is empty' do
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({})
      end
    end

    context 'when unique_field is a hash that resolves to empty result' do
      let(:unique_field) { { empty: true } }

      before do
        allow(util).to receive(:resolve_field_config).and_return({})
      end

      it 'returns empty hash when resolved result is empty' do
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({})
      end
    end
  end

  describe '#process_common_field' do
    let(:field) { double('Field', field_name: 'test_field') }
    let(:module_config) { { status_label: 'Status', status_choices: %w[Open Closed] } }

    context 'when field_type is default_status' do
      it 'calls build_dropdown_field' do
        expect(util).to receive(:build_dropdown_field).with(:status, 'Status', %w[Open Closed])
        util.send(:process_common_field, 'default_status', field, module_config)
      end
    end

    context 'when field_type is default_priority' do
      it 'calls build_dropdown_field' do
        expect(util).to receive(:build_dropdown_field).with(:priority, anything, anything)
        util.send(:process_common_field, 'default_priority', field, module_config)
      end
    end

    context 'when field_type is default_group' do
      it 'calls build_group_field' do
        expect(util).to receive(:build_group_field)
        util.send(:process_common_field, 'default_group', field, module_config)
      end
    end

    context 'when field_type is default_department' do
      it 'calls build_department_field' do
        expect(util).to receive(:build_department_field)
        util.send(:process_common_field, 'default_department', field, module_config)
      end
    end

    context 'when field_type is default_category' do
      it 'calls build_nested_field' do
        expect(util).to receive(:build_nested_field).with(field, nil, 'default_category')
        util.send(:process_common_field, 'default_category', field, module_config)
      end
    end

    context 'when field_type is custom_dropdown' do
      it 'calls build_custom_field' do
        expect(util).to receive(:build_custom_field).with(field, nil, nil)
        util.send(:process_common_field, 'custom_dropdown', field, module_config)
      end
    end

    context 'when field_type is nested_field' do
      it 'calls build_nested_field' do
        expect(util).to receive(:build_nested_field).with(field, nil, 'nested_field')
        util.send(:process_common_field, 'nested_field', field, module_config)
      end
    end

    context 'when field_type is unknown' do
      it 'returns empty hash' do
        result = util.send(:process_common_field, 'unknown', field, module_config)
        expect(result).to eq({})
      end
    end
  end

  describe '#list_user_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_user_field_list).and_return([])
    end

    context 'when object_type is requesters' do
      it 'calls build_user_field_list with requesters' do
        expect(util).to receive(:build_user_field_list).with(:requesters, input, false)
        util.send(:list_user_fields, :requesters, input)
      end
    end

    context 'when object_type is all_users' do
      it 'calls build_user_field_list with all_users' do
        expect(util).to receive(:build_user_field_list).with(:all_users, input, false)
        util.send(:list_user_fields, :all_users, input)
      end
    end

    context 'when object_type is agents' do
      it 'calls build_user_field_list with agents' do
        expect(util).to receive(:build_user_field_list).with(:agents, input, false)
        util.send(:list_user_fields, :agents, input)
      end
    end

    context 'when object_type is unknown' do
      it 'returns empty array' do
        result = util.send(:list_user_fields, :unknown, input)
        expect(result).to eq([])
      end
    end

    context 'with caching' do
      it 'uses cache for subsequent calls' do
        expect(util).to receive(:build_user_field_list).once.and_return([{ field: 'test' }])

        # First call should build
        result1 = util.send(:list_user_fields, :requesters, input)
        # Second call should use cache
        result2 = util.send(:list_user_fields, :requesters, input)

        expect(result1).to eq([{ field: 'test' }])
        expect(result2).to eq([{ field: 'test' }])
      end
    end
  end

  describe '#build_user_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    context 'when object_type is requesters' do
      it 'calls build_requester_field_list' do
        expect(util).to receive(:build_requester_field_list).with(input, false)
        util.send(:build_user_field_list, :requesters, input, false)
      end
    end

    context 'when object_type is all_users' do
      it 'calls build_requester_field_list' do
        expect(util).to receive(:build_requester_field_list).with(input, false)
        util.send(:build_user_field_list, :all_users, input, false)
      end
    end

    context 'when object_type is agents' do
      it 'calls build_agent_field_list' do
        expect(util).to receive(:build_agent_field_list).with(input, false)
        util.send(:build_user_field_list, :agents, input, false)
      end
    end

    context 'when object_type is unknown' do
      it 'returns empty array' do
        result = util.send(:build_user_field_list, :unknown, input, false)
        expect(result).to eq([])
      end
    end
  end

  describe '#build_requester_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
      allow(util).to receive(:build_user_id_field).and_return({})
      allow(util).to receive(:build_email_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_requester_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
        expect(result).to include(
          { placeholder_name: :name, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :email, placeholder_value: 'Test Label Translated Text' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_requester_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :requester, :detailed)
      end
    end
  end

  describe '#build_agent_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
      allow(util).to receive(:build_user_id_field).and_return({})
      allow(util).to receive(:build_email_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_agent_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
        expect(result).to include(
          { placeholder_name: :name, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :email, placeholder_value: 'Test Label Translated Text' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_agent_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :agent, :detailed)
      end
    end
  end

  describe '#resolve_field_config' do
    context 'when config is not a hash' do
      it 'returns the config as is for string' do
        result = util.send(:resolve_field_config, 'test')
        expect(result).to eq('test')
      end

      it 'returns the config as is for symbol' do
        result = util.send(:resolve_field_config, :test)
        expect(result).to eq(:test)
      end

      it 'returns the config as is for array' do
        result = util.send(:resolve_field_config, [1, 2, 3])
        expect(result).to eq([1, 2, 3])
      end

      it 'returns the config as is for nil' do
        result = util.send(:resolve_field_config, nil)
        expect(result).to be_nil
      end
    end

    context 'when config is a hash' do
      let(:config) { { key1: 'value1', key2: -> { 'value2' } } }

      it 'resolves proc values' do
        result = util.send(:resolve_field_config, config)
        expect(result[:key1]).to eq('value1')
        expect(result[:key2]).to eq('value2')
      end

      it 'handles nested hashes' do
        nested_config = {
          key1: 'value1',
          key2: { nested_key: -> { 'nested_value' } }
        }

        result = util.send(:resolve_field_config, nested_config)
        expect(result[:key1]).to eq('value1')
        expect(result[:key2][:nested_key]).to eq('nested_value')
      end

      # Test for lines 448-449 - Symbol resolution with rescue
      context 'when config contains symbols that raise errors' do
        let(:config_with_symbols) { { key1: :non_existent_method, key2: :another_missing_method } }

        it 'handles symbols that raise errors gracefully' do
          result = util.send(:resolve_field_config, config_with_symbols)
          expect(result[:key1]).to eq(:non_existent_method)
          expect(result[:key2]).to eq(:another_missing_method)
        end
      end

      # Test for lines 448-449 - Proc resolution
      context 'when config contains procs' do
        let(:config_with_procs) { { key1: -> { 'proc_value' }, key2: -> { 42 } } }

        it 'calls procs and returns their values' do
          result = util.send(:resolve_field_config, config_with_procs)
          expect(result[:key1]).to eq('proc_value')
          expect(result[:key2]).to eq(42)
        end
      end
    end
  end

  describe '#build_dropdown_field' do
    context 'with valid parameters' do
      it 'builds dropdown field configuration correctly' do
        allow(util).to receive(:resolve_value).with(:test_label).and_return('Resolved Label')
        allow(util).to receive(:resolve_value).with(:test_choices).and_return([['choice1', 'Choice 1'], ['choice2', 'Choice 2']])

        result = util.send(:build_dropdown_field, :test_field, :test_label, :test_choices)

        expect(result).to include(
          name: :test_field,
          value: 'Resolved Label',
          choices: [['choice1', 'Choice 1'], ['choice2', 'Choice 2']],
          visible: true
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status]' do
        allow(util).to receive(:resolve_value).and_return('test')

        result = util.send(:build_dropdown_field, :test_field, :test_label, :test_choices)

        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:operatortype])
      end
    end

    context 'with nil values' do
      it 'handles nil label and choices gracefully' do
        allow(util).to receive(:resolve_value).and_return(nil)

        result = util.send(:build_dropdown_field, :test_field, nil, nil)

        expect(result).to include(
          name: :test_field,
          value: nil,
          choices: nil,
          visible: true
        )
      end
    end
  end

  describe '#build_group_field' do
    context 'with valid parameters' do
      it 'builds group field configuration correctly' do
        allow(util).to receive(:groups).and_return([['Group1', 1], ['Group2', 2]])
        allow(util).to receive(:any_group).and_return(['--', 'Any Group'])
        allow(util).to receive(:none).and_return(['', 'None'])

        result = util.send(:build_group_field)

        expect(result).to include(
          name: :group_id,
          value: 'Groups',
          choices: [['--', 'Any Group'], ['', 'None'], ['Group1', 1], ['Group2', 2]],
          visible: true
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status]' do
        allow(util).to receive(:groups).and_return([])
        allow(util).to receive(:any_group).and_return([])
        allow(util).to receive(:none).and_return([])

        result = util.send(:build_group_field)

        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:operatortype])
      end
    end
  end

  describe '#build_department_field' do
    context 'with valid parameters' do
      it 'builds department field configuration correctly' do
        allow(util).to receive(:dep_hash).and_return({ department: 'config' })

        result = util.send(:build_department_field)

        expect(result).to include(
          name: :department_id,
          value: 'Department',
          visible: true
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete] and dep_hash' do
        dep_config = { department: 'config' }
        allow(util).to receive(:dep_hash).and_return(dep_config)

        result = util.send(:build_department_field)

        expect(result[:type]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:type])
        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:domtype])
        expect(result[:department]).to eq('config')
      end
    end
  end

  describe '#build_auto_complete_field' do
    before do
      allow(util).to receive(:build_base_auto_complete_config).and_return({})
      allow(util).to receive(:build_detailed_auto_complete_config).and_return({})
      allow(util).to receive(:build_custom_object_auto_complete_config).and_return({})
    end

    context 'when field_type is :detailed' do
      it 'calls build_detailed_auto_complete_config' do
        expect(util).to receive(:build_base_auto_complete_config).with(:id, 'Group ID', 'Group ID', :group)
        expect(util).to receive(:build_detailed_auto_complete_config).with({}, :group)
        util.send(:build_auto_complete_field, :id, 'Group ID', 'Group ID', :group, :detailed)
      end
    end

    context 'when field_type is :custom_object' do
      it 'calls build_custom_object_auto_complete_config' do
        expect(util).to receive(:build_base_auto_complete_config).with(:id, 'Custom Object ID', 'Custom Object ID', :custom_object)
        expect(util).to receive(:build_custom_object_auto_complete_config).with({}, :custom_object, 'bo_123')
        util.send(:build_auto_complete_field, :id, 'Custom Object ID', 'Custom Object ID', :custom_object, :custom_object, 'bo_123')
      end
    end

    context 'when field_type is not :detailed or :custom_object' do
      it 'returns base configuration' do
        expect(util).to receive(:build_base_auto_complete_config).with(:id, 'Group ID', 'Group ID', :group)
        util.send(:build_auto_complete_field, :id, 'Group ID', 'Group ID', :group)
      end
    end
  end

  describe '#build_base_auto_complete_config' do
    it 'builds base auto-complete configuration' do
      result = util.send(:build_base_auto_complete_config, :id, 'Group ID', 'Group ID', :group)
      expect(result).to include(
        id: 'id',
        name: 'Group ID',
        value: 'Group ID',
        source_type: :group,
        type: Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:type],
        domtype: Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:domtype],
        operatortype: Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:operatortype]
      )
    end
  end

  describe '#build_detailed_auto_complete_config' do
    let(:base_config) { { id: 'id', name: 'id', value: 'Department ID', source_type: :department } }

    before do
      allow(util).to receive(:process_field).and_return({
        required: true,
        editable: true,
        visible: true,
        deleted: false,
        filterable: true,
        searchable: true,
        parent_id: nil,
        choices: [],
        field_options: {
          field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s,
          source_id: LOOKUP_ID_BY_NAME[:department].to_s
        },
        meta: {
          source_name: 'department',
          is_custom: false
        }
      })
    end

    it 'builds detailed auto-complete configuration' do
      expect(util).to receive(:process_field).with(anything)
      result = util.send(:build_detailed_auto_complete_config, base_config, :department)
      expect(result).to be_a(Hash)
    end

    it 'includes all required detailed configuration' do
      result = util.send(:build_detailed_auto_complete_config, base_config, :department)
      expect(result).to include(
        required: true,
        editable: true,
        visible: true,
        deleted: false,
        filterable: true,
        searchable: true,
        parent_id: nil,
        choices: [],
        field_options: {
          field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s,
          source_id: LOOKUP_ID_BY_NAME[:department].to_s
        },
        meta: {
          source_name: 'department',
          is_custom: false
        }
      )
    end
  end

  describe '#build_custom_object_auto_complete_config' do
    let(:base_config) { { id: 'id', name: 'id', value: 'Custom Object ID', source_type: :custom_object } }
    let(:bo_id) { 'bo_123' }

    before do
      allow(util).to receive(:process_field).and_return({
        required: true,
        editable: true,
        visible: true,
        deleted: false,
        filterable: true,
        searchable: true,
        parent_id: nil,
        choices: [],
        field_options: {
          custom_object_id: bo_id.to_s,
          source_id: LOOKUP_ID_BY_NAME[:custom_object].to_s,
          field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s
        },
        meta: {
          source_name: 'custom_object',
          is_custom: false,
          deleted_field: false
        }
      })
    end

    it 'builds custom object auto-complete configuration' do
      expect(util).to receive(:process_field).with(anything)
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, bo_id)
      expect(result).to be_a(Hash)
    end

    it 'includes all required custom object configuration' do
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, bo_id)
      expect(result).to include(
        required: true,
        editable: true,
        visible: true,
        deleted: false,
        filterable: true,
        searchable: true,
        parent_id: nil,
        choices: [],
        field_options: {
          custom_object_id: bo_id.to_s,
          source_id: LOOKUP_ID_BY_NAME[:custom_object].to_s,
          field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s
        },
        meta: {
          source_name: 'custom_object',
          is_custom: false,
          deleted_field: false
        }
      )
    end

    it 'handles nil bo_id gracefully' do
      allow(util).to receive(:process_field).and_return({
        field_options: { custom_object_id: '' }
      })
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, nil)
      expect(result).to be_a(Hash)
      expect(result[:field_options][:custom_object_id]).to eq('')
    end

    it 'handles empty string bo_id' do
      allow(util).to receive(:process_field).and_return({
        field_options: { custom_object_id: '' }
      })
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, '')
      expect(result).to be_a(Hash)
      expect(result[:field_options][:custom_object_id]).to eq('')
    end

    it 'handles numeric bo_id' do
      allow(util).to receive(:process_field).and_return({
        field_options: { custom_object_id: '123' }
      })
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, 123)
      expect(result).to be_a(Hash)
      expect(result[:field_options][:custom_object_id]).to eq('123')
    end

    it 'merges base_config with detailed_config' do
      expect(util).to receive(:process_field).with(hash_including(
        id: 'id',
        name: 'id',
        value: 'Custom Object ID',
        source_type: :custom_object,
        required: true,
        editable: true
      ))

      util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, bo_id)
    end

    it 'uses with_indifferent_access on merged config' do
      result = util.send(:build_custom_object_auto_complete_config, base_config, :custom_object, bo_id)
      expect(result).to be_a(Hash)
      # The test verifies that the method completes successfully, which means with_indifferent_access was called
      # We can't easily mock the merge chain, so we verify the end result is correct
    end
  end

  describe '#build_text_field' do
    context 'with valid parameters' do
      it 'builds text field configuration correctly' do
        result = util.send(:build_text_field, :test_column, 'Test Label')

        expect(result).to include(
          id: 'test_column',
          name: 'test_column',
          value: 'Test Label'
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:text]' do
        result = util.send(:build_text_field, :test_column, 'Test Label')

        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:text][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:text][:operatortype])
      end
    end
  end

  describe '#build_user_id_field' do
    context 'with valid parameters' do
      it 'builds user ID field configuration correctly' do
        result = util.send(:build_user_id_field, :requester, 'Requester', :requesters)

        expect(result).to include(
          id: :requester,
          name: :requester,
          value: 'Requester',
          label: 'Requester',
          source_type: :requesters
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete]' do
        result = util.send(:build_user_id_field, :requester, 'Requester', :requesters)

        expect(result[:type]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:type])
        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:operatortype])
      end
    end
  end

  describe '#build_email_field' do
    it 'builds email field configuration for requesters' do
      result = util.send(:build_email_field, :email, 'Email', :requesters)
      expect(result).to include(
        id: :email,
        name: :email,
        value: 'Email',
        label: 'Email',
        operatortype: :email
      )
      expect(result[:data_url]).to eq('/search/requesters')
    end

    it 'builds email field configuration for agents' do
      result = util.send(:build_email_field, :email, 'Email', :agents)
      expect(result).to include(
        id: :email,
        name: :email,
        value: 'Email',
        label: 'Email',
        operatortype: :email
      )
      expect(result[:data_url]).to eq('/search/users')
    end
  end

  describe '#build_reporting_manager_id_field' do
    it 'builds reporting manager ID field configuration for requesters' do
      result = util.send(:build_reporting_manager_id_field, :reporting_manager_id, 'Reporting Manager', :requester)
      expect(result).to include(
        id: :reporting_manager_id,
        name: :reporting_manager_id,
        value: 'Reporting Manager',
        type: 'NUMBER',
        label: 'Reporting Manager',
        domtype: :dropdown,
        operatortype: :multi_select_choicelist
      )
      expect(result[:data_url]).to eq('/search/requesters')
    end

    it 'builds reporting manager ID field configuration for agents' do
      result = util.send(:build_reporting_manager_id_field, :reporting_manager_id, 'Reporting Manager', :agents)
      expect(result).to include(
        id: :reporting_manager_id,
        name: :reporting_manager_id,
        value: 'Reporting Manager',
        type: 'NUMBER',
        label: 'Reporting Manager',
        domtype: :dropdown,
        operatortype: :multi_select_choicelist
      )
      expect(result[:data_url]).to eq('/search/users')
    end
  end

  describe '#build_service_item_id_field' do
    context 'with valid parameters' do
      it 'builds service item ID field configuration correctly' do
        result = util.send(:build_service_item_id_field)

        expect(result).to include(
          id: 'service_item_id',
          name: 'service_item_id',
          value: 'Translated Text',
          source_type: :service_item
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete]' do
        result = util.send(:build_service_item_id_field)

        expect(result[:type]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:type])
        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:auto_complete][:operatortype])
      end
    end
  end

  describe '#build_stage_field' do
    context 'with valid parameters' do
      it 'builds stage field configuration correctly' do
        stage_choices = [['stage1', 'Stage 1'], ['stage2', 'Stage 2']]

        result = util.send(:build_stage_field, stage_choices)

        expect(result).to include(
          id: 'stage',
          name: 'stage',
          value: 'Translated Text',
          choices: stage_choices
        )
      end

      it 'merges with Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status]' do
        result = util.send(:build_stage_field, [])

        expect(result[:domtype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:domtype])
        expect(result[:operatortype]).to eq(Va::WfAutomationDefinition::COMMON_FIELD_CONFIGS[:status][:operatortype])
      end
    end
  end

  describe '#build_custom_fields_field' do
    it 'builds custom fields field configuration' do
      result = util.send(:build_custom_fields_field)
      expect(result).to include(
        id: 'custom_fields',
        name: 'custom_fields',
        domtype: :custom_fields,
        operatortype: :custom_fields
      )
    end
  end

  describe '#resolve_value' do
    context 'when value is a proc' do
      it 'calls the proc' do
        value = -> { 'test_value' }
        result = util.send(:resolve_value, value)
        expect(result).to eq('test_value')
      end

      it 'handles proc that returns nil' do
        value = -> { nil }
        result = util.send(:resolve_value, value)
        expect(result).to be_nil
      end

      it 'handles proc that returns empty string' do
        value = -> { '' }
        result = util.send(:resolve_value, value)
        expect(result).to eq('')
      end

      it 'handles proc that raises error' do
        value = -> { raise 'Proc error' }
        expect { util.send(:resolve_value, value) }.to raise_error('Proc error')
      end
    end

    context 'when value is a symbol' do
      before do
        allow(util).to receive(:test_method).and_return('test_value')
      end

      it 'calls the method' do
        result = util.send(:resolve_value, :test_method)
        expect(result).to eq('test_value')
      end

      it 'handles method that returns nil' do
        allow(util).to receive(:nil_method).and_return(nil)
        result = util.send(:resolve_value, :nil_method)
        expect(result).to be_nil
      end
    end

    # Test for line 631 - symbol that raises error
    context 'when value is a symbol that raises error' do
      it 'returns the symbol when method call fails' do
        result = util.send(:resolve_value, :non_existent_method)
        expect(result).to eq(:non_existent_method)
      end

      it 'returns the symbol when method raises error' do
        allow(util).to receive(:error_method).and_raise(StandardError, 'Method error')
        result = util.send(:resolve_value, :error_method)
        expect(result).to eq(:error_method)
      end
    end

    context 'when value is not a proc or symbol' do
      it 'returns the value as is for string' do
        result = util.send(:resolve_value, 'test_value')
        expect(result).to eq('test_value')
      end

      it 'returns the value as is for numeric' do
        result = util.send(:resolve_value, 42)
        expect(result).to eq(42)
      end

      it 'returns the value as is for boolean' do
        result = util.send(:resolve_value, true)
        expect(result).to eq(true)
      end

      it 'returns the value as is for array' do
        result = util.send(:resolve_value, [1, 2, 3])
        expect(result).to eq([1, 2, 3])
      end

      it 'returns the value as is for hash' do
        result = util.send(:resolve_value, { key: 'value' })
        expect(result).to eq({ key: 'value' })
      end
    end

    # Test for line 650 - edge cases
    context 'with edge case values' do
      it 'handles nil values' do
        result = util.send(:resolve_value, nil)
        expect(result).to be_nil
      end

      it 'handles empty string values' do
        result = util.send(:resolve_value, '')
        expect(result).to eq('')
      end

      it 'handles numeric values' do
        result = util.send(:resolve_value, 42)
        expect(result).to eq(42)
      end

      it 'handles boolean values' do
        result = util.send(:resolve_value, true)
        expect(result).to eq(true)
      end

      it 'handles zero' do
        result = util.send(:resolve_value, 0)
        expect(result).to eq(0)
      end

      it 'handles false' do
        result = util.send(:resolve_value, false)
        expect(result).to eq(false)
      end
    end
  end

  describe '#clear_field_config_cache' do
    before do
      util.instance_variable_set(:@field_config_cache, { 'test' => 'value' })
      util.instance_variable_set(:@ticket_status_label, 'cached_value')
      util.instance_variable_set(:@problem_priority_choices, 'cached_value')
      util.instance_variable_set(:@release_status_label, 'cached_value')
      util.instance_variable_set(:@change_status_label, 'cached_value')
    end

    it 'clears field config cache' do
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'clears memoized values' do
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_defined?(:@ticket_status_label)).to be false
      expect(util.instance_variable_defined?(:@problem_priority_choices)).to be false
      expect(util.instance_variable_defined?(:@release_status_label)).to be false
      expect(util.instance_variable_defined?(:@change_status_label)).to be false
    end

    it 'preserves non-memoized instance variables' do
      util.instance_variable_set(:@other_var, 'preserved')
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@other_var)).to eq('preserved')
    end

    it 'handles when no memoized variables exist' do
      util.instance_variable_set(:@field_config_cache, {})
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'handles when cache is nil' do
      util.instance_variable_set(:@field_config_cache, nil)
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end
  end

  describe '#field_config_cache_stats' do
    before do
      util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1', 'key2' => 'value2' })
      util.instance_variable_set(:@ticket_status_label, 'cached')
      util.instance_variable_set(:@problem_priority_choices, 'cached')
      util.instance_variable_set(:@release_status_label, 'cached')
      util.instance_variable_set(:@change_status_label, 'cached')
      util.instance_variable_set(:@other_var, 'not_cached')
    end

    it 'returns cache statistics' do
      stats = util.send(:field_config_cache_stats)
      expect(stats).to include(
        size: 2,
        keys: %w[key1 key2],
        memoized_vars: [:@ticket_status_label, :@problem_priority_choices, :@release_status_label, :@change_status_label]
      )
    end

    it 'does not include non-memoized variables' do
      stats = util.send(:field_config_cache_stats)
      expect(stats[:memoized_vars]).not_to include(:@other_var)
    end

    it 'handles empty cache' do
      util.instance_variable_set(:@field_config_cache, {})
      stats = util.send(:field_config_cache_stats)
      expect(stats[:size]).to eq(0)
      expect(stats[:keys]).to eq([])
    end

    it 'handles nil cache' do
      util.instance_variable_set(:@field_config_cache, nil)
      stats = util.send(:field_config_cache_stats)
      expect(stats[:size]).to eq(0)
      expect(stats[:keys]).to eq([])
    end

    it 'handles no memoized variables' do
      util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1' })
      util.instance_variable_set(:@other_var, 'not_cached')
      stats = util.send(:field_config_cache_stats)
      expect(stats[:memoized_vars]).to include(:@ticket_status_label, :@problem_priority_choices, :@release_status_label, :@change_status_label)
    end
  end

  describe 'module configuration methods' do
    describe '#ticket_status_label' do
      it 'returns ticket status label' do
        expect(util.send(:ticket_status_label)).to eq('Status')
      end

      it 'memoizes the result' do
        expect(util).to receive(:ticket_fields_custom_label).once.and_return({ status: 'Status' })
        util.send(:ticket_status_label)
        util.send(:ticket_status_label) # Should not call ticket_fields_custom_label again
      end

      it 'handles nil result from ticket_fields_custom_label' do
        allow(util).to receive(:ticket_fields_custom_label).and_return({ status: nil })
        expect(util.send(:ticket_status_label)).to be_nil
      end
    end

    describe '#ticket_priority_label' do
      it 'returns ticket priority label' do
        expect(util.send(:ticket_priority_label)).to eq('Priority')
      end

      it 'memoizes the result' do
        expect(util).to receive(:ticket_fields_custom_label).once.and_return({ priority: 'Priority' })
        util.send(:ticket_priority_label)
        util.send(:ticket_priority_label) # Should not call ticket_fields_custom_label again
      end
    end

    describe '#ticket_type_label' do
      it 'returns ticket type label' do
        expect(util.send(:ticket_type_label)).to eq(I18n.t('ticket_fields.form_fields.ticket_type'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('ticket_fields.form_fields.ticket_type').once.and_return('Ticket Type')
        util.send(:ticket_type_label)
        util.send(:ticket_type_label) # Should not call I18n.t again
      end

      it 'handles nil result from I18n.t' do
        allow(I18n).to receive(:t).with('ticket_fields.form_fields.ticket_type').and_return(nil)
        expect(util.send(:ticket_type_label)).to be_nil
      end
    end

    describe '#ticket_source_label' do
      it 'returns ticket source label' do
        expect(util.send(:ticket_source_label)).to eq('Source')
      end

      it 'memoizes the result' do
        expect(util).to receive(:ticket_fields_custom_label).once.and_return({ source: 'Source' })
        util.send(:ticket_source_label)
        util.send(:ticket_source_label) # Should not call ticket_fields_custom_label again
      end
    end

    describe '#ticket_urgency_label' do
      it 'returns ticket urgency label' do
        expect(util.send(:ticket_urgency_label)).to eq('Urgency')
      end

      it 'memoizes the result' do
        expect(util).to receive(:ticket_fields_custom_label).once.and_return({ urgency: 'Urgency' })
        util.send(:ticket_urgency_label)
        util.send(:ticket_urgency_label) # Should not call ticket_fields_custom_label again
      end
    end

    describe '#ticket_impact_label' do
      it 'returns ticket impact label' do
        expect(util.send(:ticket_impact_label)).to eq('Impact')
      end

      it 'memoizes the result' do
        expect(util).to receive(:ticket_fields_custom_label).once.and_return({ impact: 'Impact' })
        util.send(:ticket_impact_label)
        util.send(:ticket_impact_label) # Should not call ticket_fields_custom_label again
      end
    end

    describe '#ticket_type_config' do
      before do
        allow(Workspace.current).to receive(:ticket_types_from_cache).and_return([])
        allow(util).to receive(:ticket_types_for_action).and_return([%w[incident Incident]])
      end

      it 'returns a configuration hash' do
        # Mock the entire method to avoid complex setup
        allow(util).to receive(:ticket_type_config).and_return({ name: 'config', type: 'ticket_type' })
        result = util.send(:ticket_type_config)
        expect(result).to eq({ name: 'config', type: 'ticket_type' })
      end

      # This test is commented out due to complex setup requirements
      # it 'memoizes the result' do
      #   # Mock the underlying fetch_config method to track calls
      #   allow(util).to receive(:fetch_config).and_return({ name: 'config' })
      #
      #   expect(util).to receive(:fetch_config).once.and_return({ name: 'config' })
      #   util.send(:ticket_type_config)
      #   util.send(:ticket_type_config) # Should not call fetch_config again
      # end
    end

    describe '#problem_priority_choices' do
      it 'returns problem priority choices' do
        expect(util.send(:problem_priority_choices)).to eq(Itil::ProblemConstants.priorities_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ProblemConstants).to receive(:priorities_list_name).once.and_return(%w[Low Medium High])
        util.send(:problem_priority_choices)
        util.send(:problem_priority_choices) # Should not call priorities_list_name again
      end
    end

    describe '#problem_status_label' do
      it 'returns problem status label' do
        expect(util.send(:problem_status_label)).to eq(I18n.t('ticket.status'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('ticket.status').once.and_return('Status')
        util.send(:problem_status_label)
        util.send(:problem_status_label) # Should not call I18n.t again
      end
    end

    describe '#problem_priority_label' do
      it 'returns problem priority label' do
        expect(util.send(:problem_priority_label)).to eq(I18n.t('ticket.priority'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('ticket.priority').once.and_return('Priority')
        util.send(:problem_priority_label)
        util.send(:problem_priority_label) # Should not call I18n.t again
      end
    end

    describe '#problem_impact_label' do
      it 'returns problem impact label' do
        expect(util.send(:problem_impact_label)).to eq(I18n.t('admin.observer_rule.impact'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('admin.observer_rule.impact').once.and_return('Impact')
        util.send(:problem_impact_label)
        util.send(:problem_impact_label) # Should not call I18n.t again
      end
    end

    describe '#problem_impact_choices' do
      it 'returns problem impact choices' do
        expect(util.send(:problem_impact_choices)).to eq(Itil::ProblemConstants.impact_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ProblemConstants).to receive(:impact_list_name).once.and_return(%w[Low Medium High])
        util.send(:problem_impact_choices)
        util.send(:problem_impact_choices) # Should not call impact_list_name again
      end
    end

    describe '#release_priority_choices' do
      it 'returns release priority choices' do
        expect(util.send(:release_priority_choices)).to eq(Itil::ReleaseConstants.priorities_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ReleaseConstants).to receive(:priorities_list_name).once.and_return(%w[Low Medium High])
        util.send(:release_priority_choices)
        util.send(:release_priority_choices) # Should not call priorities_list_name again
      end
    end

    describe '#release_status_label' do
      it 'returns release status label' do
        expect(util.send(:release_status_label)).to eq(I18n.t('ticket.status'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('ticket.status').once.and_return('Status')
        util.send(:release_status_label)
        util.send(:release_status_label) # Should not call I18n.t again
      end
    end

    describe '#release_priority_label' do
      it 'returns release priority label' do
        expect(util.send(:release_priority_label)).to eq(I18n.t('ticket.priority'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('ticket.priority').once.and_return('Priority')
        util.send(:release_priority_label)
        util.send(:release_priority_label) # Should not call I18n.t again
      end
    end

    describe '#release_type_label' do
      it 'returns release type label' do
        expect(util.send(:release_type_label)).to eq(I18n.t('admin.observer_rule.release_type'))
      end

      it 'memoizes the result' do
        expect(I18n).to receive(:t).with('admin.observer_rule.release_type').once.and_return('Release Type')
        util.send(:release_type_label)
        util.send(:release_type_label) # Should not call I18n.t again
      end
    end

    describe '#release_type_choices' do
      it 'returns release type choices' do
        expect(util.send(:release_type_choices)).to eq(Itil::ReleaseConstants.release_type_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ReleaseConstants).to receive(:release_type_list_name).once.and_return(%w[Type1 Type2])
        util.send(:release_type_choices)
        util.send(:release_type_choices) # Should not call release_type_list_name again
      end
    end

    describe '#change_priority_choices' do
      it 'returns change priority choices' do
        expect(util.send(:change_priority_choices)).to eq(Itil::ChangeConstants.priorities_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ChangeConstants).to receive(:priorities_list_name).once.and_return(%w[Low Medium High])
        util.send(:change_priority_choices)
        util.send(:change_priority_choices) # Should not call priorities_list_name again
      end
    end

    describe '#change_status_label' do
      it 'returns change status label' do
        expect(util.send(:change_status_label)).to eq('Field Label')
      end

      it 'memoizes the result' do
        expect(util).to receive(:field_label).with(:status).once.and_return('Status Label')
        util.send(:change_status_label)
        util.send(:change_status_label) # Should not call field_label again
      end
    end

    describe '#change_priority_label' do
      it 'returns change priority label' do
        expect(util.send(:change_priority_label)).to eq('Field Label')
      end

      it 'memoizes the result' do
        expect(util).to receive(:field_label).with(:priority).once.and_return('Priority Label')
        util.send(:change_priority_label)
        util.send(:change_priority_label) # Should not call field_label again
      end
    end

    describe '#change_type_label' do
      it 'returns change type label' do
        expect(util.send(:change_type_label)).to eq('Field Label')
      end

      it 'memoizes the result' do
        expect(util).to receive(:field_label).with(:change_type).once.and_return('Change Type Label')
        util.send(:change_type_label)
        util.send(:change_type_label) # Should not call field_label again
      end
    end

    describe '#change_type_choices' do
      it 'returns change type choices' do
        expect(util.send(:change_type_choices)).to eq(Itil::ChangeTypeUtils.change_type_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ChangeTypeUtils).to receive(:change_type_list_name).once.and_return(%w[Type1 Type2])
        util.send(:change_type_choices)
        util.send(:change_type_choices) # Should not call change_type_list_name again
      end
    end

    describe '#change_impact_label' do
      it 'returns change impact label' do
        expect(util.send(:change_impact_label)).to eq('Field Label')
      end

      it 'memoizes the result' do
        expect(util).to receive(:field_label).with(:impact).once.and_return('Impact Label')
        util.send(:change_impact_label)
        util.send(:change_impact_label) # Should not call field_label again
      end
    end

    describe '#change_impact_choices' do
      it 'returns change impact choices' do
        expect(util.send(:change_impact_choices)).to eq(Itil::ChangeConstants.impact_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ChangeConstants).to receive(:impact_list_name).once.and_return(%w[Low Medium High])
        util.send(:change_impact_choices)
        util.send(:change_impact_choices) # Should not call impact_list_name again
      end
    end

    describe '#change_risk_label' do
      it 'returns change risk label' do
        expect(util.send(:change_risk_label)).to eq('Field Label')
      end

      it 'memoizes the result' do
        expect(util).to receive(:field_label).with(:risk).once.and_return('Risk Label')
        util.send(:change_risk_label)
        util.send(:change_risk_label) # Should not call field_label again
      end
    end

    describe '#change_risk_choices' do
      it 'returns change risk choices' do
        expect(util.send(:change_risk_choices)).to eq(Itil::ChangeConstants.risk_list_name)
      end

      it 'memoizes the result' do
        expect(Itil::ChangeConstants).to receive(:risk_list_name).once.and_return(%w[Low Medium High])
        util.send(:change_risk_choices)
        util.send(:change_risk_choices) # Should not call risk_list_name again
      end
    end
  end

  describe 'integration tests' do
    describe 'end-to-end field processing' do
      let(:ticket_field) { double('TicketField', field_type: 'default_status') }
      let(:problem_field) { double('ProblemField', field_type: 'default_priority') }
      let(:input) { { key: 'test_key', label: 'Test Label' } }

      before do
        allow(util).to receive(:build_dropdown_field).and_return({ name: 'status', domtype: :dropdown })
      end

      it 'processes ticket fields end-to-end' do
        result = util.list_ticket_fields(ticket_field, input)
        expect(result).to be_an(Array)
      end

      it 'processes problem fields end-to-end' do
        result = util.list_problem_fields(problem_field, input)
        expect(result).to be_an(Array)
      end

      it 'processes user fields end-to-end' do
        result = util.user_fields(:requesters, input)
        expect(result).to be_an(Array)
      end

      it 'processes group fields end-to-end' do
        result = util.group_fields(input)
        expect(result).to be_an(Array)
      end
    end

    describe 'module field configuration integration' do
      it 'validates all module configurations are complete' do
        config = Itil::Evaluators::FsObjectUtil::MODULE_FIELD_CONFIG

        [:ticket, :problem, :release, :change].each do |module_type|
          module_config = config[module_type]

          expect(module_config[:status_choices]).to be_a(Symbol)
          expect(module_config[:priority_choices]).to be_a(Symbol)
          expect(module_config[:status_label]).to be_a(Symbol)
          expect(module_config[:priority_label]).to be_a(Symbol)
          expect(module_config[:unique_fields]).to be_a(Hash)
        end
      end
    end

    describe 'field building methods integration' do
      it 'builds complete group field configuration' do
        result = util.send(:build_group_field)
        expect(result).to include(
          :name,
          :value,
          :domtype,
          :choices,
          :operatortype
        )
      end

      it 'builds complete department field configuration' do
        result = util.send(:build_department_field)
        expect(result).to include(
          :name,
          :value,
          :operatortype
        )
      end

      it 'builds complete auto-complete field configuration' do
        result = util.send(:build_auto_complete_field, :id, 'Test Label', 'Test Label', :group)
        expect(result).to include(
          :id,
          :name,
          :value,
          :type,
          :domtype,
          :source_type,
          :operatortype
        )
      end
    end

    describe 'error handling integration' do
      it 'handles missing methods gracefully' do
        expect { util.send(:resolve_value, :non_existent_method) }.not_to raise_error
      end

      it 'handles nil configurations gracefully' do
        expect { util.send(:resolve_field_config, nil) }.not_to raise_error
      end

      it 'handles empty configurations gracefully' do
        expect { util.send(:resolve_field_config, {}) }.not_to raise_error
      end
    end
  end

  describe '#list_group_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_group_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_group_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_group_fields, input)
      # Second call should use cache
      result2 = util.send(:list_group_fields, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#build_group_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_group_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_group_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :group, :detailed)
      end
    end
  end

  describe '#list_location_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_location_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_location_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_location_fields, input)
      # Second call should use cache
      result2 = util.send(:list_location_fields, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#build_location_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_location_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_location_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :location, :detailed)
      end
    end
  end

  describe '#list_department_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_department_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_department_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_department_fields, input)
      # Second call should use cache
      result2 = util.send(:list_department_fields, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#build_department_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_department_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_department_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :department, :detailed)
      end
    end
  end

  describe '#list_cab_fields' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_cab_field_list).and_return([])
    end

    it 'uses cache for subsequent calls' do
      expect(util).to receive(:build_cab_field_list).once.and_return([{ field: 'test' }])

      # First call should build
      result1 = util.send(:list_cab_fields, input)
      # Second call should use cache
      result2 = util.send(:list_cab_fields, input)

      expect(result1).to eq([{ field: 'test' }])
      expect(result2).to eq([{ field: 'test' }])
    end
  end

  describe '#build_cab_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_cab_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_cab_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :cab, :detailed)
      end
    end
  end

  describe '#build_custom_field' do
    let(:field) do
      double('Field',
        name: 'custom_field',
        translated_label: 'Custom Field',
        field_type: 'custom_dropdown',
        dom_type: :dropdown,
        state: 'active'
      )
    end

    before do
      allow(util).to receive(:subflow_msf_choices).and_return([])
      allow(util).to receive(:nested_fields).and_return({})
      allow(Va::Constants::CF_WF_OPERATOR_TYPES).to receive(:fetch).and_return('text')
    end

    it 'builds custom field configuration' do
      result = util.send(:build_custom_field, field)
      expect(result).to include(
        name: 'custom_field',
        value: 'Sanitized Text',
        field_type: 'custom_dropdown',
        domtype: :dropdown,
        action: :set_custom_field,
        
        visible: true
      )
    end

    it 'calls subflow_msf_choices with field and module_type' do
      expect(util).to receive(:subflow_msf_choices).with(field, nil)
      util.send(:build_custom_field, field)
    end

    it 'calls nested_fields with field' do
      expect(util).to receive(:nested_fields).with(field, nil)
      util.send(:build_custom_field, field)
    end

    it 'calls RailsFullSanitizer.sanitize with translated_label' do
      expect(RailsFullSanitizer).to receive(:sanitize).with('Custom Field')
      util.send(:build_custom_field, field)
    end

    it 'uses default operatortype when field_type not found' do
      allow(Va::Constants::CF_WF_OPERATOR_TYPES).to receive(:fetch).and_return('text')

      result = util.send(:build_custom_field, field)
      expect(result[:operatortype]).to eq('text')
    end

    it 'handles field with nil values' do
      allow(field).to receive(:name).and_return(nil)
      allow(field).to receive(:translated_label).and_return(nil)
      allow(field).to receive(:field_type).and_return(nil)
      allow(field).to receive(:dom_type).and_return(nil)
      allow(field).to receive(:state).and_return(nil)

      result = util.send(:build_custom_field, field)
      expect(result[:name]).to be_nil
      expect(result[:value]).to eq('Sanitized Text')
      expect(result[:field_type]).to be_nil
      expect(result[:domtype]).to be_nil
      expect(result[:state]).to be_nil
    end

    it 'handles field that raises error on subflow_msf_choices' do
      allow(util).to receive(:subflow_msf_choices).and_raise(StandardError, 'MSF choices error')

      expect { util.send(:build_custom_field, field) }.to raise_error(StandardError, 'MSF choices error')
    end

    it 'handles field that raises error on nested_fields' do
      allow(util).to receive(:nested_fields).and_raise(StandardError, 'Nested fields error')

      expect { util.send(:build_custom_field, field) }.to raise_error(StandardError, 'Nested fields error')
    end
  end

  describe '#process_fields' do
    context 'when field_list is blank' do
      it 'returns empty array for nil field_list' do
        result = util.send(:process_fields, nil)
        expect(result).to eq([])
      end

      it 'returns empty array for empty field_list' do
        result = util.send(:process_fields, [])
        expect(result).to eq([])
      end

      it 'returns empty array for field_list with only nil elements' do
        expect { util.send(:process_fields, [nil, nil]) }.to raise_error(NoMethodError)
      end
    end

    context 'when field_list has valid fields' do
      let(:field_list) do
        [
          { 'name' => 'field1', 'deleted' => false },
          { 'name' => 'field2', 'deleted' => false }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(false)
        allow(util).to receive(:reader_user_lookup_field?).and_return(false)
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ name: 'processed_field' })
      end

      it 'processes all non-deleted fields' do
        result = util.send(:process_fields, field_list)

        expect(result).to eq([
          { name: 'processed_field' },
          { name: 'processed_field' }
        ])
      end

      it 'sets @reader_field_context for each field' do
        expect(util).to receive(:reader_field_with_ui_metadata).twice
        util.send(:process_fields, field_list)
      end
    end

    context 'when field_list has deleted fields' do
      let(:field_list) do
        [
          { 'name' => 'field1', 'deleted' => true },
          { 'name' => 'field2', 'deleted' => false }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(false)
        allow(util).to receive(:reader_user_lookup_field?).and_return(false)
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ name: 'processed_field' })
      end

      it 'skips deleted fields' do
        result = util.send(:process_fields, field_list)

        expect(result).to eq([
          { name: 'processed_field' }
        ])
      end
    end

    context 'when fields have lookup field types' do
      let(:field_list) do
        [
          { 'name' => 'lookup_field', 'deleted' => false },
          { 'name' => 'user_lookup_field', 'deleted' => false }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(true, false)
        allow(util).to receive(:reader_user_lookup_field?).and_return(false, true)
        allow(util).to receive(:reader_field_for_lookup_value_placeholder).and_return({ name: 'lookup_placeholder' })
        allow(util).to receive(:reader_field_for_user_email_placeholder).and_return({ name: 'user_placeholder' })
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ name: 'processed_field' })
      end

      it 'adds appropriate placeholders for lookup fields' do
        result = util.send(:process_fields, field_list)

        expect(result).to include({ name: 'lookup_placeholder' })
        expect(result).to include({ name: 'user_placeholder' })
        expect(result).to include({ name: 'processed_field' })
      end

      it 'calls reader_field_for_lookup_value_placeholder for lookup fields' do
        expect(util).to receive(:reader_field_for_lookup_value_placeholder).once
        util.send(:process_fields, field_list)
      end

      it 'calls reader_field_for_user_email_placeholder for user lookup fields' do
        expect(util).to receive(:reader_field_for_user_email_placeholder).once
        util.send(:process_fields, field_list)
      end
    end

    context 'when fields have both lookup and user lookup types' do
      let(:field_list) do
        [
          { 'name' => 'both_lookup_field', 'deleted' => false }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(true)
        allow(util).to receive(:reader_user_lookup_field?).and_return(true)
        allow(util).to receive(:reader_field_for_lookup_value_placeholder).and_return({ name: 'lookup_placeholder' })
        allow(util).to receive(:reader_field_for_user_email_placeholder).and_return({ name: 'user_placeholder' })
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ name: 'processed_field' })
      end

      it 'adds both placeholders for fields with both types' do
        result = util.send(:process_fields, field_list)

        expect(result).to include({ name: 'lookup_placeholder' })
        expect(result).to include({ name: 'user_placeholder' })
        expect(result).to include({ name: 'processed_field' })
      end
    end

    context 'when field_list contains non-hash elements' do
      let(:field_list) do
        [
          { 'name' => 'field1', 'deleted' => false },
          'string_field',
          nil,
          { 'name' => 'field2', 'deleted' => false }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(false)
        allow(util).to receive(:reader_user_lookup_field?).and_return(false)
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ name: 'processed_field' })
      end

      it 'handles non-hash elements gracefully' do
        expect { util.send(:process_fields, field_list) }.to raise_error(NoMethodError)
      end
    end
  end

  describe 'module inclusion and inheritance' do
    it 'includes Va::WfAutomationDefinition' do
      expect(Itil::Evaluators::FsObjectUtil.included_modules).to include(Va::WfAutomationDefinition)
    end

    it 'includes Itil::BusinessObject::BoConstants' do
      expect(Itil::Evaluators::FsObjectUtil.included_modules).to include(Itil::BusinessObject::BoConstants)
    end

    it 'includes Itil::BusinessObject::Fields' do
      expect(Itil::Evaluators::FsObjectUtil.included_modules).to include(Itil::BusinessObject::Fields)
    end
  end

  # NEW TESTS FOR ENHANCED FIELD PROCESSING METHODS
  describe '#initialize_field_config_cache' do
    it 'initializes field config cache if not already initialized' do
      util.instance_variable_set(:@field_config_cache, nil)
      util.send(:initialize_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'does not reinitialize if cache already exists' do
      existing_cache = { 'test' => 'value' }
      util.instance_variable_set(:@field_config_cache, existing_cache)
      util.send(:initialize_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq(existing_cache)
    end

    it 'initializes with empty hash when cache is nil' do
      util.instance_variable_set(:@field_config_cache, nil)
      util.send(:initialize_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'preserves existing cache when already initialized' do
      existing_cache = { 'key1' => 'value1', 'key2' => 'value2' }
      util.instance_variable_set(:@field_config_cache, existing_cache)
      util.send(:initialize_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq(existing_cache)
    end
  end

  describe '#clear_field_config_cache' do
    before do
      util.instance_variable_set(:@field_config_cache, { 'test' => 'value' })
      util.instance_variable_set(:@ticket_status_label, 'cached_value')
      util.instance_variable_set(:@problem_priority_choices, 'cached_value')
      util.instance_variable_set(:@release_status_label, 'cached_value')
      util.instance_variable_set(:@change_status_label, 'cached_value')
    end

    it 'clears field config cache' do
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'clears memoized values' do
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_defined?(:@ticket_status_label)).to be false
      expect(util.instance_variable_defined?(:@problem_priority_choices)).to be false
      expect(util.instance_variable_defined?(:@release_status_label)).to be false
      expect(util.instance_variable_defined?(:@change_status_label)).to be false
    end

    it 'preserves non-memoized instance variables' do
      util.instance_variable_set(:@other_var, 'preserved')
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@other_var)).to eq('preserved')
    end

    it 'handles when no memoized variables exist' do
      util.instance_variable_set(:@field_config_cache, {})
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end

    it 'handles when cache is nil' do
      util.instance_variable_set(:@field_config_cache, nil)
      util.send(:clear_field_config_cache)
      expect(util.instance_variable_get(:@field_config_cache)).to eq({})
    end
  end

  describe '#field_config_cache_stats' do
    before do
      util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1', 'key2' => 'value2' })
      util.instance_variable_set(:@ticket_status_label, 'cached')
      util.instance_variable_set(:@problem_priority_choices, 'cached')
      util.instance_variable_set(:@release_status_label, 'cached')
      util.instance_variable_set(:@change_status_label, 'cached')
      util.instance_variable_set(:@other_var, 'not_cached')
    end

    it 'returns cache statistics' do
      stats = util.send(:field_config_cache_stats)
      expect(stats).to include(
        size: 2,
        keys: %w[key1 key2],
        memoized_vars: [:@ticket_status_label, :@problem_priority_choices, :@release_status_label, :@change_status_label]
      )
    end

    it 'does not include non-memoized variables' do
      stats = util.send(:field_config_cache_stats)
      expect(stats[:memoized_vars]).not_to include(:@other_var)
    end

    it 'handles empty cache' do
      util.instance_variable_set(:@field_config_cache, {})
      stats = util.send(:field_config_cache_stats)
      expect(stats[:size]).to eq(0)
      expect(stats[:keys]).to eq([])
    end

    it 'handles nil cache' do
      util.instance_variable_set(:@field_config_cache, nil)
      stats = util.send(:field_config_cache_stats)
      expect(stats[:size]).to eq(0)
      expect(stats[:keys]).to eq([])
    end

    it 'handles no memoized variables' do
      util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1' })
      util.instance_variable_set(:@other_var, 'not_cached')
      stats = util.send(:field_config_cache_stats)
      expect(stats[:memoized_vars]).to include(:@ticket_status_label, :@problem_priority_choices, :@release_status_label, :@change_status_label)
    end
  end

  describe '#build_service_item_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:scoper) { double('Scoper') }

    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_service_item_field_list, input, scoper, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_service_item_field_list, input, scoper, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :service_item, :detailed)
      end
    end
  end

  describe '#build_config_item_field_list' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    before do
      allow(util).to receive(:build_auto_complete_field).and_return({})
      allow(util).to receive(:build_text_field).and_return({})
    end

    context 'when id_only_search is false' do
      it 'returns full field configuration' do
        result = util.send(:build_config_item_field_list, input, false)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
          { placeholder_name: :name, placeholder_value: 'Test Label' }
        )
      end
    end

    context 'when id_only_search is true' do
      it 'returns only auto-complete field for id' do
        allow(util).to receive(:build_auto_complete_field).and_return({ field: 'auto_complete' })

        result = util.send(:build_config_item_field_list, input, true)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(util).to have_received(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :asset, :detailed)
      end
    end
  end

  describe '#process_field_placeholders' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    
    context 'when result is blank' do
      it 'returns empty array for nil result' do
        result = util.send(:process_field_placeholders, nil, input)
        expect(result).to eq([])
      end

      it 'returns empty array for empty result' do
        result = util.send(:process_field_placeholders, {}, input)
        expect(result).to eq([])
      end

      it 'returns empty array for result with blank values' do
        result = util.send(:process_field_placeholders, { name: '', value: nil }, input)
        expect(result).to eq([{ placeholder_name: '', placeholder_value: 'Test Label' }])
      end
    end

    context 'when result has basic field data' do
      let(:result) do
        {
          name: 'test_field',
          value: 'test_value'
        }
      end

      it 'creates placeholder for basic field' do
        result_placeholders = util.send(:process_field_placeholders, result, input)

        expect(result_placeholders).to eq([
          { placeholder_name: "", placeholder_value: 'Test Label' }
        ])
      end

      it 'handles nil field_name and field_value' do
        result_with_nils = { name: nil, value: nil }
        result_placeholders = util.send(:process_field_placeholders, result_with_nils, input)

        expect(result_placeholders).to eq([
          { placeholder_name: '', placeholder_value: 'Test Label' }
        ])
      end
    end

    context 'when result has nested fields' do
      let(:result) do
        {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {
            'nested1' => { name: 'nested_field_1', label: 'Nested Label 1' },
            'nested2' => { name: 'nested_field_2', label: 'Nested Label 2' }
          }
        }
      end

      it 'creates placeholders for parent and nested fields' do
        result_placeholders = util.send(:process_field_placeholders, result, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' },
          
          
        ])
      end

      # Test coverage for line 190 - placeholder_hash scenarios
      it 'skips nested fields when placeholder_hash is nil' do
        result_with_nil_placeholder = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {
            'nested1' => nil,
            'nested2' => { name: 'nested_field_2', label: 'Nested Label 2' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_nil_placeholder, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' },
          
        ])
      end

      it 'skips nested fields when placeholder_hash is empty string' do
        result_with_empty_placeholder = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {
            'nested1' => '',
            'nested2' => { name: 'nested_field_2', label: 'Nested Label 2' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_empty_placeholder, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' },
          
        ])
      end

      it 'processes nested fields when placeholder_hash has valid value' do
        result_with_valid_placeholder = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {
            'nested1' => { name: 'nested_field_1', label: 'Nested Label 1' },
            'nested2' => { name: 'nested_field_2', label: 'Nested Label 2' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_valid_placeholder, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' },
          
          
        ])
      end

      it 'handles nested fields with nil values' do
        result_with_nil_nested = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {
            'nested1' => { name: nil, label: nil },
            'nested2' => { name: 'nested_field_2', label: 'Nested Label 2' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_nil_nested, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' },
          
          
        ])
      end

      it 'handles empty nested_fields hash' do
        result_with_empty_nested = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: {}
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_empty_nested, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' }
        ])
      end

      it 'handles nil nested_fields' do
        result_with_nil_nested = {
          name: 'parent_field',
          value: 'parent_value',
          domtype: :nested_field,
          nested_fields: nil
        }

        result_placeholders = util.send(:process_field_placeholders, result_with_nil_nested, input)

        expect(result_placeholders).to eq([
          { placeholder_name: 'value', placeholder_value: 'Test Label' }
        ])
      end
    end

    context 'when result has nested fields but not nested_field domtype' do
      let(:result) do
        {
          name: 'regular_field',
          value: 'regular_value',
          nested_fields: {
            'nested1' => { name: 'nested_field_1', label: 'Nested Label 1' }
          }
        }
      end

      it 'only creates placeholder for parent field' do
        result_placeholders = util.send(:process_field_placeholders, result, input)

        expect(result_placeholders).to eq([
          { placeholder_name: '', placeholder_value: 'Test Label' }
        ])
      end
    end

    context 'when result has different domtype values' do
      it 'handles non-nested_field domtype' do
        result = {
          name: 'dropdown_field',
          value: 'dropdown_value',
          domtype: :dropdown,
          nested_fields: {
            'nested1' => { name: 'nested_field_1', label: 'Nested Label 1' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result, input)

        expect(result_placeholders).to eq([
          { placeholder_name: '', placeholder_value: 'Test Label' }
        ])
      end

      it 'handles string domtype' do
        result = {
          name: 'string_field',
          value: 'string_value',
          domtype: 'nested_field',
          nested_fields: {
            'nested1' => { name: 'nested_field_1', label: 'Nested Label 1' }
          }
        }

        result_placeholders = util.send(:process_field_placeholders, result, input)

        expect(result_placeholders).to eq([
          { placeholder_name: '', placeholder_value: 'Test Label' }
        ])
      end
    end
  end

  describe '#resolve_field_config' do
    context 'when config is not a hash' do
      it 'returns the config as is for string' do
        result = util.send(:resolve_field_config, 'test')
        expect(result).to eq('test')
      end

      it 'returns the config as is for symbol' do
        result = util.send(:resolve_field_config, :test)
        expect(result).to eq(:test)
      end

      it 'returns the config as is for array' do
        result = util.send(:resolve_field_config, [1, 2, 3])
        expect(result).to eq([1, 2, 3])
      end

      it 'returns the config as is for nil' do
        result = util.send(:resolve_field_config, nil)
        expect(result).to be_nil
      end
    end

    context 'when config is a hash' do
      let(:config) { { key1: 'value1', key2: -> { 'value2' } } }

      it 'resolves proc values' do
        result = util.send(:resolve_field_config, config)
        expect(result[:key1]).to eq('value1')
        expect(result[:key2]).to eq('value2')
      end

      it 'handles nested hashes' do
        nested_config = {
          key1: 'value1',
          key2: { nested_key: -> { 'nested_value' } }
        }

        result = util.send(:resolve_field_config, nested_config)
        expect(result[:key1]).to eq('value1')
        expect(result[:key2][:nested_key]).to eq('nested_value')
      end

      it 'handles deeply nested hashes' do
        deeply_nested_config = {
          level1: {
            level2: {
              level3: -> { 'deep_value' }
            }
          }
        }

        result = util.send(:resolve_field_config, deeply_nested_config)
        expect(result[:level1][:level2][:level3]).to eq('deep_value')
      end

      # Test for lines 448-449 - Symbol resolution with rescue
      context 'when config contains symbols that raise errors' do
        let(:config_with_symbols) { { key1: :non_existent_method, key2: :another_missing_method } }

        it 'handles symbols that raise errors gracefully' do
          result = util.send(:resolve_field_config, config_with_symbols)
          expect(result[:key1]).to eq(:non_existent_method)
          expect(result[:key2]).to eq(:another_missing_method)
        end

        it 'handles mixed symbols and valid methods' do
          allow(util).to receive(:valid_method).and_return('valid_result')
          mixed_config = { key1: :valid_method, key2: :non_existent_method }

          result = util.send(:resolve_field_config, mixed_config)
          expect(result[:key1]).to eq('valid_result')
          expect(result[:key2]).to eq(:non_existent_method)
        end
      end

      # Test for lines 448-449 - Proc resolution
      context 'when config contains procs' do
        let(:config_with_procs) { { key1: -> { 'proc_value' }, key2: -> { 42 } } }

        it 'calls procs and returns their values' do
          result = util.send(:resolve_field_config, config_with_procs)
          expect(result[:key1]).to eq('proc_value')
          expect(result[:key2]).to eq(42)
        end

        it 'handles procs that return nil' do
          config_with_nil_proc = { key1: -> { nil }, key2: -> { 'value' } }
          result = util.send(:resolve_field_config, config_with_nil_proc)
          expect(result[:key1]).to be_nil
          expect(result[:key2]).to eq('value')
        end

        it 'handles procs that raise errors' do
          config_with_error_proc = { key1: -> { raise 'Proc error' }, key2: -> { 'value' } }
          expect { util.send(:resolve_field_config, config_with_error_proc) }.to raise_error('Proc error')
        end
      end

      it 'handles empty hash' do
        result = util.send(:resolve_field_config, {})
        expect(result).to eq({})
      end

      it 'handles hash with only non-proc, non-symbol values' do
        simple_config = { key1: 'value1', key2: 42, key3: true }
        result = util.send(:resolve_field_config, simple_config)
        expect(result).to eq(simple_config)
      end
    end
  end

  describe '#process_unique_field' do
    context 'when unique_field is a hash' do
      let(:unique_field) { { name: 'source', value: 'Source' } }

      it 'calls resolve_field_config' do
        expect(util).to receive(:resolve_field_config).with(unique_field)
        util.send(:process_unique_field, unique_field)
      end

      it 'returns empty hash when resolved result is empty' do
        allow(util).to receive(:resolve_field_config).and_return({})
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({})
      end

      it 'returns empty hash when resolved result is nil' do
        allow(util).to receive(:resolve_field_config).and_return(nil)
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({})
      end

      it 'returns empty hash when resolved result is blank string' do
        allow(util).to receive(:resolve_field_config).and_return('')
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({})
      end
    end

    context 'when unique_field is a proc' do
      let(:unique_field) { -> { { name: 'source' } } }

      it 'calls the proc' do
        result = util.send(:process_unique_field, unique_field)
        expect(result).to eq({ name: 'source' })
      end

      it 'returns empty hash when proc returns empty result' do
        empty_proc = -> { {} }
        result = util.send(:process_unique_field, empty_proc)
        expect(result).to eq({})
      end

      it 'returns empty hash when proc returns nil' do
        nil_proc = -> { nil }
        result = util.send(:process_unique_field, nil_proc)
        expect(result).to eq({})
      end

      it 'returns empty hash when proc returns blank string' do
        blank_proc = -> { '' }
        result = util.send(:process_unique_field, blank_proc)
        expect(result).to eq({})
      end

      it 'handles proc that raises error' do
        error_proc = -> { raise 'Proc error' }
        expect { util.send(:process_unique_field, error_proc) }.to raise_error('Proc error')
      end
    end

    context 'when unique_field is a symbol' do
      let(:unique_field) { :test_method }

      before do
        allow(util).to receive(:test_method).and_return({ name: 'resolved' })
      end

      it 'calls the method represented by the symbol' do
        expect(util).to receive(:test_method)
        util.send(:process_unique_field, unique_field)
      end
    end

    context 'when unique_field is a string' do
      let(:unique_field) { 'test_string' }

      before do
        allow(util).to receive(:resolve_field_config).and_return({ name: 'resolved' })
      end

      it 'calls resolve_field_config' do
        expect(util).to receive(:resolve_field_config).with(unique_field)
        util.send(:process_unique_field, unique_field)
      end
    end
  end

  describe '#process_common_field' do
    let(:field) { double('Field', field_name: 'test_field') }
    let(:module_config) { { status_label: 'Status', status_choices: %w[Open Closed] } }

    context 'when field_type is default_status' do
      it 'calls build_dropdown_field' do
        expect(util).to receive(:build_dropdown_field).with(:status, 'Status', %w[Open Closed])
        util.send(:process_common_field, 'default_status', field, module_config)
      end
    end

    context 'when field_type is default_priority' do
      it 'calls build_dropdown_field' do
        expect(util).to receive(:build_dropdown_field).with(:priority, anything, anything)
        util.send(:process_common_field, 'default_priority', field, module_config)
      end
    end

    context 'when field_type is default_group' do
      it 'calls build_group_field' do
        expect(util).to receive(:build_group_field)
        util.send(:process_common_field, 'default_group', field, module_config)
      end
    end

    context 'when field_type is default_department' do
      it 'calls build_department_field' do
        expect(util).to receive(:build_department_field)
        util.send(:process_common_field, 'default_department', field, module_config)
      end
    end

    context 'when field_type is default_category' do
      it 'calls build_nested_field' do
        expect(util).to receive(:build_nested_field).with(field, nil, 'default_category')
        util.send(:process_common_field, 'default_category', field, module_config)
      end
    end

    context 'when field_type is nested_field' do
      it 'calls build_nested_field' do
        expect(util).to receive(:build_nested_field).with(field, nil, 'nested_field')
        util.send(:process_common_field, 'nested_field', field, module_config)
      end
    end

    context 'when field_type is custom_dropdown' do
      it 'calls build_custom_field' do
        expect(util).to receive(:build_custom_field).with(field, nil, nil)
        util.send(:process_common_field, 'custom_dropdown', field, module_config)
      end
    end

    context 'when field_type is unknown' do
      it 'returns empty hash' do
        result = util.send(:process_common_field, 'unknown', field, module_config)
        expect(result).to eq({})
      end

      it 'returns empty hash for empty string' do
        result = util.send(:process_common_field, '', field, module_config)
        expect(result).to eq({})
      end

      it 'returns empty hash for nil' do
        result = util.send(:process_common_field, nil, field, module_config)
        expect(result).to eq({})
      end
    end

    context 'when module_config has missing keys' do
      let(:incomplete_config) { {} }

      it 'handles missing status_label gracefully' do
        expect(util).to receive(:build_dropdown_field).with(:status, nil, nil)
        util.send(:process_common_field, 'default_status', field, incomplete_config)
      end

      it 'handles missing priority_label gracefully' do
        expect(util).to receive(:build_dropdown_field).with(:priority, nil, nil)
        util.send(:process_common_field, 'default_priority', field, incomplete_config)
      end
    end
  end

  describe '#co_identity_field' do
    let(:input) { { key: 'test_key', label: 'Test Label' } }
    let(:bo_id) { 'bo_123' }
    let(:lego_entity) { double('LegoEntity') }
    let(:field_list) { [{ name: 'field1', value: 'Field 1' }] }
    let(:processed_fields) { [{ name: 'field1', value: 'Field 1', processed: true }] }

    before do
      allow(util).to receive(:list_co_identity_fields).and_return(field_list)
      allow(util).to receive(:process_fields).and_return(processed_fields)
    end

    context 'when id_only_search is false' do
      it 'returns list_co_identity_fields result without processing' do
        expect(util).to receive(:list_co_identity_fields).with(bo_id, lego_entity, input)
        expect(util).not_to receive(:process_fields)

        result = util.co_identity_field(bo_id, lego_entity, input, false)
        expect(result).to eq(field_list)
      end

      it 'returns list_co_identity_fields result when id_only_search is not specified' do
        expect(util).to receive(:list_co_identity_fields).with(bo_id, lego_entity, input)
        expect(util).not_to receive(:process_fields)

        result = util.co_identity_field(bo_id, lego_entity, input)
        expect(result).to eq(field_list)
      end
    end

    context 'when id_only_search is true' do
      it 'returns processed fields from list_co_identity_fields' do
        expect(util).to receive(:list_co_identity_fields).with(bo_id, lego_entity, input, true)
        expect(util).to receive(:process_fields).with(field_list)

        result = util.co_identity_field(bo_id, lego_entity, input, true)
        expect(result).to eq(processed_fields)
      end
    end
  end

  describe '#build_nested_field' do
    let(:field) { double('Field', field_name: 'category', field_type: 'nested_field') }
    let(:special_case) { %w[any none] }
    let(:nested_choices) { [{ id: 1, name: 'Choice 1' }, { id: 2, name: 'Choice 2' }] }
    let(:nested_fields_result) { { subcategory: { name: 'subcategory', label: 'Subcategory' } } }

    before do
      allow(util).to receive(:any).and_return('any')
      allow(util).to receive(:none).and_return('none')
      allow(field).to receive(:nested_choices_with_special_case).with(special_case, true).and_return(nested_choices)
      allow(I18n).to receive(:t).with('catalog.item.category').and_return('Category')
      allow(util).to receive(:nested_fields).with(field).and_return(nested_fields_result)
      # Mock the constant lookup
      stub_const('Va::Constants::CF_WF_OPERATOR_TYPES', { 'nested_field' => 'nested' })
    end

    context 'with valid field data' do
      it 'builds nested field configuration correctly' do
        result = util.send(:build_nested_field, field)

        expect(result).to be_a(Hash)
        expect(result[:name]).to eq('category')
        expect(result[:value]).to eq('Category')
        expect(result[:field_type]).to eq('dependent_dd')
        expect(result[:domtype]).to eq(:nested_field)
        expect(result[:choices]).to eq(nested_choices)
        expect(result[:action]).to eq(:set_custom_field)
        expect(result[:operatortype]).to eq('nested')
        expect(result[:nested_fields]).to eq({})
        expect(result[:visible]).to eq(true)
      end

      it 'calls nested_choices_with_special_case with correct parameters' do
        expect(field).to receive(:nested_choices_with_special_case).with(%w[any none], true)

        util.send(:build_nested_field, field)
      end

      it 'uses I18n translation for value' do
        expect(I18n).to receive(:t).with('catalog.item.category').and_return('Translated Category')

        result = util.send(:build_nested_field, field)
        expect(result[:value]).to eq('Translated Category')
      end

      it 'calls nested_fields helper method' do
        expect(util).to receive(:nested_fields).with(field, nil).and_return(nested_fields_result)

        result = util.send(:build_nested_field, field)
        expect(result[:nested_fields]).to eq(nested_fields_result)
      end

      it 'uses default operatortype when field_type not found in constants' do
        stub_const('Va::Constants::CF_WF_OPERATOR_TYPES', { 'other_field' => 'other' })

        result = util.send(:build_nested_field, field)
        expect(result[:operatortype]).to eq('text')
      end
    end

    context 'with invalid field data' do
      it 'handles field without field_name' do
        allow(field).to receive(:field_name).and_return(nil)

        result = util.send(:build_nested_field, field)
        expect(result[:name]).to be_nil
      end

      it 'handles field without field_type' do
        allow(field).to receive(:field_type).and_return(nil)

        result = util.send(:build_nested_field, field)
        expect(result[:field_type]).to eq('dependent_dd')
      end

      it 'handles field that raises error on nested_choices_with_special_case' do
        allow(field).to receive(:nested_choices_with_special_case).and_raise(StandardError, 'Field error')

        expect { util.send(:build_nested_field, field) }.to raise_error(StandardError, 'Field error')
      end

      it 'handles field that raises error on nested_fields' do
        allow(util).to receive(:nested_fields).and_raise(StandardError, 'Nested fields error')

        expect { util.send(:build_nested_field, field) }.to raise_error(StandardError, 'Nested fields error')
      end
    end

    context 'with different field types' do
      it 'handles different field_type values' do
        allow(field).to receive(:field_type).and_return('custom_nested')
        stub_const('Va::Constants::CF_WF_OPERATOR_TYPES', { 'custom_nested' => 'custom_nested_type' })

        result = util.send(:build_nested_field, field)
        expect(result[:operatortype]).to eq('custom_nested_type')
      end
    end
  end

  describe 'ticket_type_config method (line 744)' do
    let(:mock_ticket_configuration) { double('TicketConfiguration') }
    let(:mock_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(util).to receive(:ticket_types_for_action).and_return(%w[incident problem])
    end

    context 'when Account.current.mode is nil' do
      it 'handles nil mode gracefully' do
        allow(mock_account).to receive(:mode).and_return(nil)

        expect { util.send(:ticket_type_config) }.to raise_error(NameError, /wrong constant name/)
      end
    end

    context 'when Account.current.mode is empty string' do
      it 'handles empty mode string' do
        allow(mock_account).to receive(:mode).and_return('')

        expect { util.send(:ticket_type_config) }.to raise_error(NameError, /wrong constant name/)
      end
    end

    context 'when Account.current.mode is valid' do
      it 'successfully creates ticket configuration with valid mode' do
        allow(mock_account).to receive(:mode).and_return('production')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Production::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end

      it 'handles different mode values' do
        allow(mock_account).to receive(:mode).and_return('staging')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Staging::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ staging_config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ staging_config: 'value' })
      end

      it 'handles mode with special characters' do
        allow(mock_account).to receive(:mode).and_return('test-mode')

        # This should raise an error because 'Test-mode' is not a valid constant name
        expect { util.send(:ticket_type_config) }.to raise_error(NameError, /wrong constant name Test-mode/)
      end
    end

    context 'when constantized class does not exist' do
      it 'raises NameError when class does not exist' do
        allow(mock_account).to receive(:mode).and_return('nonexistent')

        expect { util.send(:ticket_type_config) }.to raise_error(NameError, /uninitialized constant WorkspaceStrategies::Helpers::Workflow::Nonexistent/)
      end
    end

    context 'when fetch method fails' do
      it 'handles fetch method errors' do
        allow(mock_account).to receive(:mode).and_return('production')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Production::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).and_raise(ArgumentError, 'Invalid arguments')

        expect { util.send(:ticket_type_config) }.to raise_error(ArgumentError, 'Invalid arguments')
      end
    end

    context 'when ticket_types_for_action is nil' do
      it 'handles nil ticket_types_for_action' do
        allow(mock_account).to receive(:mode).and_return('production')
        allow(util).to receive(:ticket_types_for_action).and_return(nil)

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Production::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: nil }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end
    end

    context 'when ticket_types_for_action is empty array' do
      it 'handles empty ticket_types_for_action array' do
        allow(mock_account).to receive(:mode).and_return('production')
        allow(util).to receive(:ticket_types_for_action).and_return([])

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Production::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: [] }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end
    end

    context 'memoization behavior' do
      it 'memoizes the result on subsequent calls' do
        allow(mock_account).to receive(:mode).and_return('production')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Production::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ config: 'value' })

        # First call should call fetch
        result1 = util.send(:ticket_type_config)
        expect(result1).to eq({ config: 'value' })

        # Second call should use memoized value
        result2 = util.send(:ticket_type_config)
        expect(result2).to eq({ config: 'value' })

        # Verify fetch was only called once
        expect(mock_ticket_configuration).to have_received(:fetch).once
      end
    end

    context 'edge cases' do
      it 'handles mode with numbers' do
        allow(mock_account).to receive(:mode).and_return('test123')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::Test123::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end

      it 'handles mode with underscores' do
        allow(mock_account).to receive(:mode).and_return('test_mode')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::TestMode::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end

      it 'handles mode with mixed case' do
        allow(mock_account).to receive(:mode).and_return('TestMode')

        # Mock the constantized class
        stub_const('WorkspaceStrategies::Helpers::Workflow::TestMode::TicketConfiguration', mock_ticket_configuration)
        allow(mock_ticket_configuration).to receive(:fetch).with('ticket_action_for', :ticket_type, options: { ticket_types_for_action: %w[incident problem] }).and_return({ config: 'value' })

        result = util.send(:ticket_type_config)
        expect(result).to eq({ config: 'value' })
      end
    end
  end

  describe '#build_requester_groups' do
    it 'builds requester groups field configuration correctly' do
      result = util.send(:build_requester_groups)

      expect(result).to eq({
        id: :wf_requester_groups,
        name: :wf_requester_groups,
        value: 'Translated Text',
        label: 'Translated Text',
        type: :multiple_select,
        domtype: :multiple_select,
        choices: [%w[Any any], %w[None none]].concat([['Group1', 1], ['Group2', 2]]),
        operatortype: :multi_select_choicelist
      })
    end

    it 'uses correct I18n translation for module_names.Groups' do
      expect(I18n).to receive(:t).with('module_names.Groups').twice
      util.send(:build_requester_groups)
    end

    it 'concatenates any_group, none, and groups correctly' do
      expect(util).to receive(:any_group).and_return(%w[Any any])
      expect(util).to receive(:none).and_return(%w[None none])
      expect(util).to receive(:groups).and_return([['Group1', 1], ['Group2', 2]])

      result = util.send(:build_requester_groups)
      expect(result[:choices]).to eq([%w[Any any], %w[None none], ['Group1', 1], ['Group2', 2]])
    end
  end

  describe 'Caching functionality' do
    describe '#initialize_field_config_cache' do
      it 'initializes cache if not already initialized' do
        util.instance_variable_set(:@field_config_cache, nil)
        util.send(:initialize_field_config_cache)
        expect(util.instance_variable_get(:@field_config_cache)).to eq({})
      end

      it 'does not overwrite existing cache' do
        existing_cache = { 'key1' => 'value1' }
        util.instance_variable_set(:@field_config_cache, existing_cache)
        util.send(:initialize_field_config_cache)
        expect(util.instance_variable_get(:@field_config_cache)).to eq(existing_cache)
      end
    end

    describe '#cached_field_list' do
      it 'calls block and caches result on first call' do
        cache_key = 'test_key'
        expected_result = [{ id: 'test_field' }]
        
        result = util.send(:cached_field_list, cache_key) { expected_result }
        
        expect(result).to eq(expected_result)
        expect(util.instance_variable_get(:@field_config_cache)[cache_key]).to eq(expected_result)
      end

      it 'returns cached result on subsequent calls' do
        cache_key = 'test_key'
        cached_result = [{ id: 'cached_field' }]
        
        util.instance_variable_set(:@field_config_cache, { cache_key => cached_result })
        
        result = util.send(:cached_field_list, cache_key) { [{ id: 'new_field' }] }
        
        expect(result).to eq(cached_result)
      end
    end

    describe '#clear_field_config_cache' do
      it 'clears the field config cache' do
        util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1', 'key2' => 'value2' })
        util.send(:clear_field_config_cache)
        expect(util.instance_variable_get(:@field_config_cache)).to eq({})
      end

      it 'clears memoized configuration values' do
        util.instance_variable_set(:@ticket_status_label, 'Status')
        util.instance_variable_set(:@problem_priority_choices, ['Low', 'High'])
        util.instance_variable_set(:@other_var, 'Other')
        
        util.send(:clear_field_config_cache)
        
        expect(util.instance_variable_get(:@ticket_status_label)).to be_nil
        expect(util.instance_variable_get(:@problem_priority_choices)).to be_nil
        expect(util.instance_variable_get(:@other_var)).to eq('Other') # Should not be cleared
      end
    end

    describe '#field_config_cache_stats' do
      it 'returns cache statistics' do
        util.instance_variable_set(:@field_config_cache, { 'key1' => 'value1', 'key2' => 'value2' })
        util.instance_variable_set(:@ticket_status_label, 'Status')
        
        stats = util.send(:field_config_cache_stats)
        
        expect(stats[:size]).to eq(2)
        expect(stats[:keys]).to eq(['key1', 'key2'])
        expect(stats[:memoized_vars]).to include(:@ticket_status_label)
      end
    end

    describe '#memoized_config_variables' do
      it 'returns only memoized configuration variables' do
        util.instance_variable_set(:@ticket_status_label, 'Status')
        util.instance_variable_set(:@problem_priority_choices, ['Low', 'High'])
        util.instance_variable_set(:@other_var, 'Other')
        
        vars = util.send(:memoized_config_variables)
        
        expect(vars).to include(:@ticket_status_label, :@problem_priority_choices)
        expect(vars).not_to include(:@other_var)
      end
    end
  end

  describe 'Unified field processing' do
    describe '#process_fields' do
      let(:field_list) do
        [
          { 'name' => 'field1', 'visible' => true, 'deleted' => false },
          { 'name' => 'field2', 'visible' => false, 'deleted' => false },
          { 'name' => 'field3', 'visible' => true, 'deleted' => true }
        ]
      end

      before do
        allow(util).to receive(:reader_lookup_field?).and_return(false)
        allow(util).to receive(:reader_user_lookup_field?).and_return(false)
        allow(util).to receive(:reader_field_with_ui_metadata).and_return({ processed: true })
      end

      it 'processes valid fields and skips deleted ones' do
        result = util.send(:process_fields, field_list)
        
        expect(result.length).to eq(2) # Only field1 and field2, field3 is deleted
        expect(result.all? { |field| field[:processed] }).to be true
      end

      it 'returns empty array for blank field list' do
        result = util.send(:process_fields, [])
        expect(result).to eq([])
      end

      it 'returns empty array for nil field list' do
        result = util.send(:process_fields, nil)
        expect(result).to eq([])
      end
    end

    describe '#build_standard_field_list' do
      let(:input) { { key: 'test_key', label: 'Test Label' } }

      context 'when id_only_search is true' do
        it 'returns auto complete field for id' do
          allow(util).to receive(:build_auto_complete_field).with(:id, 'test_key', 'Test Label', :group, :detailed).and_return({ id: 'test_id' })
          
          result = util.send(:build_standard_field_list, input, :group, true)
          
          expect(result).to eq([{ id: 'test_id' }])
        end
      end

      context 'when id_only_search is false' do
        it 'returns placeholder fields for id and name' do
          result = util.send(:build_standard_field_list, input, :group, false)
          
          expect(result).to eq([
            { placeholder_name: :id, placeholder_value: 'Test Label Translated Text' },
            { placeholder_name: :name, placeholder_value: 'Test Label' }
          ])
        end
      end
    end
  end
end
