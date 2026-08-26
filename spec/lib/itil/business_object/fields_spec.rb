# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::BusinessObject::Fields, type: :unit do
  let(:fields_module) { Class.new { include Itil::BusinessObject::Fields }.new }

  before(:each) do
    # Mock I18n translations
    allow(I18n).to receive(:t).and_return('Translated Text')

    # Mock workspace and account
    allow(Workspace).to receive(:current).and_return(double('Workspace'))
    allow(Account).to receive(:current).and_return(double('Account', mode: 'test'))

    # Mock constants
    stub_const('FIELD_TYPES', { section: 'SECTION', auto_complete: 'AUTO_COMPLETE', dropdown: 'DROPDOWN' })
    stub_const('FIELD_OPTIONS_FIELD_TYPE', { drop_down: 2, auto_complete: 1 })
    stub_const('LOOKUP_ID_BY_NAME', { location: 6, service_item: 4, custom_object: -1 })
    stub_const('LOOKUP_NAME_BY_ID', { 6 => :location, 4 => :service_item, -1 => :custom_object })
    stub_const('DD_SOURCE_ID_BY_NAME', { ticket: 0, problem: 1, change: 2, release: 3, requester: 4, service_item: 5 })
    stub_const('DD_SOURCE_NAME_BY_ID', { 0 => 'ticket', 1 => 'problem', 2 => 'change', 3 => 'release', 4 => 'requester', 5 => 'service_item' })

    # No need to mock to_bool as it's defined as a String monkey patch

    # Mock methods
    allow(fields_module).to receive(:workspace_context).and_return(double('WorkspaceContext'))
    allow(fields_module).to receive(:current_account).and_return(
      double('Account', cmdb_locations: double('Locations', arrange: [{ id: 1, name: 'Location 1' }]))
    )
    allow(fields_module).to receive(:list_dd_choice).and_return(%w[choice1 choice2])
    allow(fields_module).to receive(:label_for_dd).and_return({ field_name: 'Test Field', is_custom: false })
    allow(fields_module).to receive(:level_label_dep_dd).and_return({ level: 'Test Level' })
    allow(fields_module).to receive(:location_tree).and_return([{ id: 1, name: 'Location 1' }])
  end

  describe '#choices_for_entity' do
    let(:lego_entity) do
      {
        'fields' => [
          {
            'name' => 'bo_display_id',
            'type' => 'NUMBER',
            'field_options' => {}
          },
          {
            'name' => 'test_field',
            'type' => 'DROPDOWN',
            'field_options' => { 'source_id' => '1' }
          }
        ]
      }
    end

    it 'processes all fields when id_only_search is false' do
      expect(fields_module).to receive(:process_field).twice
      result = fields_module.choices_for_entity(lego_entity)
      expect(result['fields'].length).to eq(2)
    end

    it 'processes all fields when id_only_search parameter is not provided' do
      expect(fields_module).to receive(:process_field).twice
      result = fields_module.choices_for_entity(lego_entity)
      expect(result['fields'].length).to eq(2)
    end

    it 'processes all fields when subflow_meta is false' do
      expect(fields_module).to receive(:process_field).twice
      result = fields_module.choices_for_entity(lego_entity, subflow_meta: false)
      expect(result['fields'].length).to eq(2)
      expect(result['fields'].first['name']).to eq('bo_display_id')
    end

    context 'when subflow_meta is true' do
      let(:lego_entity_with_excluded_fields) do
        {
          'fields' => [
            {
              'name' => 'bo_created_by',
              'type' => 'NUMBER',
              'field_options' => {}
            },
            {
              'name' => 'bo_updated_by',
              'type' => 'NUMBER',
              'field_options' => {}
            },
            {
              'name' => 'bo_created_at',
              'type' => 'DATE',
              'field_options' => {}
            },
            {
              'name' => 'bo_updated_at',
              'type' => 'DATE',
              'field_options' => {}
            },
            {
              'name' => 'custom_field',
              'type' => 'TEXT',
              'field_options' => {}
            }
          ]
        }
      end

      it 'filters out excluded fields when subflow_meta is true' do
        expect(fields_module).to receive(:process_field).once
        result = fields_module.choices_for_entity(lego_entity_with_excluded_fields, subflow_meta: true)
        expect(result['fields'].length).to eq(1)
        expect(result['fields'].first['name']).to eq('custom_field')
        expect(result['fields'].map { |f| f['name'] }).not_to include('bo_created_by', 'bo_updated_by', 'bo_created_at', 'bo_updated_at')
      end

      it 'processes remaining fields after filtering excluded fields' do
        expect(fields_module).to receive(:process_field).with(hash_including('name' => 'custom_field'))
        fields_module.choices_for_entity(lego_entity_with_excluded_fields, subflow_meta: true)
      end
    end
  end

  describe '#process_field' do
    context 'when field is a dropdown field' do
      let(:dropdown_field) do
        {
          'name' => 'test_dropdown',
          'type' => 'DROPDOWN',
          'field_options' => { 'source_id' => '1', 'field_id' => '123', 'field_type' => '2' }
        }.with_indifferent_access
      end

      it 'processes dropdown field with valid choices' do
        allow(fields_module).to receive(:list_dd_choice).and_return(%w[choice1 choice2])
        allow(fields_module).to receive(:label_for_dd).and_return({ field_name: 'Test Field', is_custom: false })
        result = fields_module.process_field(dropdown_field.dup)
        # Basic verification that the method was called and processed the field
        expect(result).to be_a(Hash)
        expect(result['choices']).to eq(%w[choice1 choice2])
      end

      it 'handles dropdown field with no choices' do
        allow(fields_module).to receive(:list_dd_choice).and_return(nil)
        result = fields_module.process_field(dropdown_field.dup)

        expect(result).to be_a(Hash)
        expect(result['choices']).to eq([])
      end

      it 'processes section field with level labels' do
        section_field = dropdown_field.merge('type' => 'SECTION')
        allow(fields_module).to receive(:level_label_dep_dd).and_return({ level: 'Test Level' })

        result = fields_module.process_field(section_field.dup)
        expect(result).to be_a(Hash)
      end
    end

    context 'when field is an autocomplete field' do
      let(:autocomplete_field) do
        {
          'name' => 'test_autocomplete',
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'source_id' => '6', 'field_type' => '1' }
        }.with_indifferent_access
      end

      it 'processes location autocomplete field' do
        allow(fields_module).to receive(:current_account).and_return(
          double('Account', cmdb_locations: double('Locations', arrange: [{ id: 1, name: 'Location 1' }]))
        )

        result = fields_module.process_field(autocomplete_field.dup)
        expect(result).to be_a(Hash)
      end

      it 'processes service item autocomplete field' do
        service_item_field = autocomplete_field.merge('field_options' => { 'source_id' => '4' })

        result = fields_module.process_field(service_item_field.dup)
        expect(result).to be_a(Hash)
      end

      it 'processes custom object field with existing business object' do
        custom_object_field = autocomplete_field.merge(
          'field_options' => { 'source_id' => '-1', 'custom_object_id' => '123' }
        )
        allow(fields_module).to receive(:workspace_context).and_return(
          double('WorkspaceContext', business_objects: double('BusinessObjects', find_by: double('BusinessObject')))
        )

        result = fields_module.process_field(custom_object_field.dup)
        expect(result).to be_a(Hash)
      end

      it 'processes custom object field with deleted business object' do
        custom_object_field = autocomplete_field.merge(
          'field_options' => { 'source_id' => '-1', 'custom_object_id' => '123' }
        )
        allow(fields_module).to receive(:workspace_context).and_return(
          double('WorkspaceContext', business_objects: double('BusinessObjects', find_by: nil))
        )

        result = fields_module.process_field(custom_object_field.dup)
        expect(result).to be_a(Hash)
      end
    end

    context 'when field is a relationship field' do
      let(:relationship_field) do
        {
          'name' => 'test_relationship',
          'type' => 'RELATIONSHIP',
          'field_options' => { 'source_id' => '6', 'field_type' => '1' }
        }.with_indifferent_access
      end

      it 'processes relationship field similar to autocomplete' do
        result = fields_module.process_field(relationship_field.dup)
        expect(result).to be_a(Hash)
      end
    end

    it 'returns the field unchanged if no processing is needed' do
      simple_field = { 'name' => 'simple_field', 'type' => 'TEXT' }
      result = fields_module.process_field(simple_field)
      expect(result).to eq(simple_field)
    end
  end

  describe '#bo_dropdown_field?' do
    it 'returns true for section field' do
      field = { 'type' => 'SECTION' }
      expect(fields_module.bo_dropdown_field?(field)).to be true
    end

    it 'returns true for auto_complete dropdown field' do
      field = {
        'type' => 'AUTO_COMPLETE',
        'field_options' => { 'field_type' => 2 }
      }
      expect(fields_module.bo_dropdown_field?(field)).to be true
    end

    it 'returns true for dropdown field' do
      field = {
        'type' => 'DROPDOWN',
        'field_options' => { 'field_type' => 2 }
      }
      expect(fields_module.bo_dropdown_field?(field)).to be true
    end

    it 'returns false for non-dropdown field' do
      field = { 'type' => 'TEXT' }
      expect(fields_module.bo_dropdown_field?(field)).to be false
    end
  end

  describe '#standard_lookup_sources_for_list' do
    let(:department_source) { { name: :department, label: 'Departments', id: 3, lego_id: 4 } }
    let(:asset_source) { { name: :asset, label: 'Assets', id: 0, lego_id: 1 } }
    let(:custom_object_source) { { name: :custom_object, label: 'Custom Objects', id: -1 } }

    before do
      allow(fields_module).to receive(:ws_lookup_sources).and_return([asset_source.dup, department_source.dup, custom_object_source.dup])
    end

    context 'when MSP plugin is enabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:msp_plugin).and_return(true)
        allow(Itil::Department).to receive(:translated_key).with('departments').and_return('Companies')
      end

      it 'returns sources with custom_object excluded' do
        result = fields_module.standard_lookup_sources_for_list
        expect(result.map { |s| s[:name] }).to contain_exactly(:asset, :department)
      end

      it 'replaces department label with Companies' do
        result = fields_module.standard_lookup_sources_for_list
        department = result.find { |s| s[:name] == :department }
        expect(department[:label]).to eq('Companies')
      end

      it 'calls Itil::Department.translated_key for department source when mapping' do
        expect(Itil::Department).to receive(:translated_key).with('departments').and_return('Companies')
        fields_module.standard_lookup_sources_for_list
      end

      it 'leaves other sources unchanged' do
        result = fields_module.standard_lookup_sources_for_list
        asset = result.find { |s| s[:name] == :asset }
        expect(asset[:label]).to eq('Assets')
      end
    end

    context 'when MSP plugin is not enabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:msp_plugin).and_return(false)
      end

      it 'returns sources as-is without running map (early return)' do
        result = fields_module.standard_lookup_sources_for_list
        expect(result.map { |s| s[:name] }).to contain_exactly(:asset, :department)
      end

      it 'keeps department label as Departments' do
        result = fields_module.standard_lookup_sources_for_list
        department = result.find { |s| s[:name] == :department }
        expect(department[:label]).to eq('Departments')
      end

      it 'does not call Itil::Department.translated_key (map is skipped)' do
        expect(Itil::Department).not_to receive(:translated_key)
        fields_module.standard_lookup_sources_for_list
      end
    end
  end

  describe '#list_all_fields' do
    before do
      allow(fields_module).to receive(:list_all_dropdown_fields).and_return([])
      allow(Workspace).to receive(:current).and_return(double('Workspace', business_objects: double('Relation', where: [])))
      allow(fields_module).to receive(:standard_lookup_sources_for_list).and_return([{ name: :department, label: 'Companies', id: 3 }])
      allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return([])
    end

    it 'uses standard_lookup_sources_for_list for standard_objects options' do
      result = fields_module.list_all_fields

      expect(fields_module).to have_received(:standard_lookup_sources_for_list)
      expect(BusinessObjectBlueprint).to have_received(:render_as_json)
        .with([{ name: :department, label: 'Companies', id: 3 }], hash_including(view: :list_fields_std_object))
      expect(result[:lookup]).to be_an(Array)
      standard_group = result[:lookup].find { |g| g[:groupName] == :standard_objects }
      expect(standard_group).to be_present
      expect(standard_group[:options]).to eq([])
    end
  end

  describe 'integration with workspace context' do
    it 'calls workspace_context with correct workspace' do
      workspace = double('Workspace')
      lego_entity = { 'fields' => [] }

      expect(fields_module).to receive(:workspace_context).with(workspace)
      fields_module.choices_for_entity(lego_entity, workspace: workspace)
    end

    it 'uses current workspace when no workspace is provided' do
      lego_entity = { 'fields' => [] }

      expect(fields_module).to receive(:workspace_context).with(Workspace.current)
      fields_module.choices_for_entity(lego_entity)
    end
  end

  describe 'service_catalog_shared_fields support' do
    let(:mock_reference_form) do
      double('ReferenceForm', fields: [
        double('Field',
          id: 'shared-field-uuid-1',
          label: 'Test Shared Drop',
          type: 'custom_dropdown',
          field_type: 'custom_dropdown',
          deleted: false,
          choices: [
            double('Choice', id: 'choice-1', value: 'First choice'),
            double('Choice', id: 'choice-2', value: 'Second choice')
          ]
        ),
        double('Field',
          id: 'shared-field-uuid-2',
          label: 'Deleted Field',
          type: 'custom_dropdown',
          field_type: 'custom_dropdown',
          deleted: true,
          choices: []
        )
      ])
    end

    before do
      stub_const('DD_SOURCE_ID_BY_NAME', DD_SOURCE_ID_BY_NAME.merge(service_catalog_shared_fields: 6))
      stub_const('DD_SOURCE_NAME_BY_ID', DD_SOURCE_NAME_BY_ID.merge(6 => :service_catalog_shared_fields))
      stub_const('CUSTOM_FIELD_PROPS', { custom_dropdown: { type: 'custom_dropdown' } })
      stub_const('Workspace::PRIMARY_WORKSPACE_DISPLAY_ID', 2)

      workspace = double('Workspace', id: 1, display_id: 2)
      allow(workspace).to receive(:service_catalog_reference_form).and_return(mock_reference_form)
      allow(workspace).to receive(:association).with(:service_catalog_reference_form).and_return(double('Association', loaded?: true))
      allow(Workspace).to receive(:current).and_return(workspace)

      allow(fields_module).to receive(:workspace_context).and_return(workspace)

      # Mock feature flag
      allow(Account.current).to receive(:itsm_custom_object_shared_fields?).and_return(true)

      # Mock ServiceCatalog::ReferenceForm.find_shared_field
      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field) do |field_id, **_options|
        mock_reference_form.fields.detect { |f| f.id == field_id && !f.deleted }
      end
    end

    describe '#list_dropdown_fields' do
      context 'when source is :service_catalog_shared_fields' do
        before do
          allow(ReferenceForm::ServiceObjects::FilterParams).to receive(:new).and_return(double(call: {}))
          allow(ReferenceForm::ServiceObjects::FilterFields).to receive(:new).and_return(double(call: [mock_reference_form.fields.first]))
          allow(BusinessObjectBlueprint).to receive(:render_as_json).and_return({ fields: [] })
        end

        it 'retrieves shared fields from reference form and filters deleted fields' do
          result = fields_module.list_dropdown_fields(:service_catalog_shared_fields)
          expect(result).to eq({ fields: [] })
        end

        it 'preloads service_catalog_reference_form when association is not loaded' do
          workspace_unloaded = double('Workspace', id: 1, display_id: 2)
          allow(workspace_unloaded).to receive(:service_catalog_reference_form).and_return(mock_reference_form)
          allow(workspace_unloaded).to receive(:association).with(:service_catalog_reference_form).and_return(double('Association', loaded?: false))
          allow(fields_module).to receive(:workspace_context).and_return(workspace_unloaded)

          preloader = double('Preloader', call: nil)
          expect(ActiveRecord::Associations::Preloader).to receive(:new)
            .with(records: [workspace_unloaded], associations: :service_catalog_reference_form)
            .and_return(preloader)
          expect(preloader).to receive(:call)

          fields_module.list_dropdown_fields(:service_catalog_shared_fields)
        end

        it 'skips preload when association is already loaded' do
          expect(ActiveRecord::Associations::Preloader).not_to receive(:new)
          fields_module.list_dropdown_fields(:service_catalog_shared_fields)
        end

        it 'uses service_catalog_shared_fields blueprint view' do
          # Mock flag first to enable shared fields feature
          allow(Account.current).to receive(:itsm_custom_object_shared_fields?).and_return(true)

          nested_field = double('NestedField', id: 'sub-1', name: 'sub_field', label: 'Sub Field')
          dependent_field = double('DependentField',
            id: 'dep-field-uuid',
            name: 'dependent_dropdown',
            label: 'Dependent Dropdown',
            field_type: 'nested_field',
            deleted: false,
            type: 'custom_dropdown',
            archived?: false,
            fields: [nested_field]
          )

          # Mock workspace_context and reference form
          workspace_context = double('WorkspaceContext')
          reference_form = double('ReferenceForm', fields: [dependent_field])
          allow(fields_module).to receive(:workspace_context).and_return(workspace_context)
          allow(workspace_context).to receive(:service_catalog_reference_form).and_return(reference_form)
          allow(workspace_context).to receive(:association).with(:service_catalog_reference_form).and_return(double('Association', loaded?: true))

          # Mock the filter chain
          filter_params = double('FilterParams')
          allow(ReferenceForm::ServiceObjects::FilterParams).to receive(:new).and_return(double(call: filter_params))
          allow(ReferenceForm::ServiceObjects::FilterFields).to receive(:new).and_return(double(call: [dependent_field]))

          # Spy on blueprint rendering - verify it's called with the correct view
          expect(BusinessObjectBlueprint).to receive(:render_as_json)
            .with([dependent_field], hash_including(view: :service_catalog_shared_fields, root: :fields))
            .and_return({ fields: [{ 'id' => 'dep-field-uuid', 'is_dependent_field' => true }] })

          result = fields_module.list_dropdown_fields(:service_catalog_shared_fields)

          # Verify the blueprint was called and returned fields
          expect(result[:fields]).to be_present
        end

        it 'returns empty hash when reference_form is nil' do
          workspace_without_form = double('Workspace', id: 1, display_id: 2)
          allow(workspace_without_form).to receive(:service_catalog_reference_form).and_return(nil)
          allow(workspace_without_form).to receive(:association).with(:service_catalog_reference_form).and_return(double('Association', loaded?: true))
          allow(fields_module).to receive(:workspace_context).and_return(workspace_without_form)

          result = fields_module.list_dropdown_fields(:service_catalog_shared_fields)
          expect(result).to eq({ fields: [] })
        end

        it 'returns list of shared fields including nested fields' do
          # Override the CUSTOM_FIELD_PROPS stub to use numeric type
          stub_const('CUSTOM_FIELD_PROPS', { custom_dropdown: { type: 1003 } })

          # Use the constant value to ensure fields match the filter criteria
          field_type_value = 1003

          # Create field doubles - type must match CUSTOM_FIELD_PROPS value to pass the dropdown filter
          simple_field = double('SimpleField',
            id: 'simple-uuid',
            name: 'simple_dropdown',
            label: 'Simple Dropdown',
            field_type: 'custom_dropdown',
            type: field_type_value,
            deleted: false,
            archived?: false,
            fields: []
          )

          nested_child = double('NestedChild',
            id: 'nested-child-uuid',
            name: 'nested_child',
            label: 'Nested Child',
            type: field_type_value,
            deleted: false
          )

          dependent_field = double('DependentField',
            id: 'dependent-uuid',
            name: 'dependent_dropdown',
            label: 'Dependent Dropdown',
            field_type: 'nested_field',
            type: field_type_value,
            deleted: false,
            archived?: false,
            fields: [nested_child]
          )

          # Mock workspace and reference form
          # Important: fields must be a real array that responds to .select
          fields_array = [simple_field, dependent_field]
          workspace_context = double('WorkspaceContext')
          reference_form = double('ReferenceForm')
          allow(reference_form).to receive(:fields).and_return(fields_array)
          allow(fields_module).to receive(:workspace_context).and_return(workspace_context)
          allow(workspace_context).to receive(:service_catalog_reference_form).and_return(reference_form)
          allow(workspace_context).to receive(:association).with(:service_catalog_reference_form).and_return(double('Association', loaded?: true))

          # Override the before block mocks to return our test fields
          filter_params_instance = double('FilterParamsInstance')
          allow(filter_params_instance).to receive(:call).and_return({filter: :active})

          # FilterFields should return our both fields for blueprint rendering
          filter_fields_instance = double('FilterFieldsInstance')
          allow(filter_fields_instance).to receive(:call).and_return([simple_field, dependent_field])

          allow(ReferenceForm::ServiceObjects::FilterParams).to receive(:new).and_return(filter_params_instance)
          allow(ReferenceForm::ServiceObjects::FilterFields).to receive(:new).and_return(filter_fields_instance)

          # DO NOT mock the blueprint - let it actually execute to test is_dependent_field logic
          # Remove the mock from the before block to allow real blueprint execution
          allow(BusinessObjectBlueprint).to receive(:render_as_json).and_call_original

          # The blueprint will render the fields we pass in with the :service_catalog_shared_fields view
          # This will execute the dependent field type check
          result = fields_module.list_dropdown_fields(:service_catalog_shared_fields)

          # Verify the result contains both fields (blueprint returns string keys, not symbols)
          expect(result).to be_a(Hash)
          expect(result).to have_key('fields')
          expect(result['fields']).to be_an(Array)
          expect(result['fields'].length).to eq(2)

          # Verify is_dependent_field values are set correctly by the blueprint
          simple_result = result['fields'].find { |f| f['id'] == 'simple-uuid' }
          dependent_result = result['fields'].find { |f| f['id'] == 'dependent-uuid' }

          # Blueprint should detect nested_field type as dependent
          expect(simple_result['is_dependent_field']).to eq(false)  # custom_dropdown
          expect(dependent_result['is_dependent_field']).to eq(true)  # nested_field
        end
      end
    end

    describe '#list_dd_choice' do
      before do
        allow(fields_module).to receive(:list_dd_choice).and_call_original
      end

      it 'returns choices for valid shared field' do
        field_options = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-1' }
        result = fields_module.list_dd_choice(field_options)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result.first).to include(id: 'choice-1', value: 'First choice')
      end

      it 'returns false when field is deleted or not found' do
        field_options = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-2' }
        result = fields_module.list_dd_choice(field_options)
        expect(result).to be_falsey
      end
    end

    describe '#label_for_dd' do
      before do
        allow(fields_module).to receive(:label_for_dd).and_call_original
      end

      it 'returns field name and is_custom true for service_catalog_shared_fields' do
        field_param = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-1' }
        result = fields_module.label_for_dd(field_param)
        expect(result).to eq({ field_name: 'Test Shared Drop', is_custom: true })
      end

      it 'returns nil when shared field is not found' do
        field_param = { 'source_id' => '6', 'field_id' => 'non-existent-uuid' }
        result = fields_module.label_for_dd(field_param)
        expect(result).to be_nil
      end
    end

    describe '#get_dropdown_mod_name' do
      it 'returns empty string for service_catalog_shared_fields' do
        field_options = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-1' }
        result = fields_module.send(:get_dropdown_mod_name, field_options)
        expect(result).to eq('')
      end
    end

    describe '#level_label_dep_dd' do
      before do
        allow(fields_module).to receive(:level_label_dep_dd).and_call_original
      end

      it 'returns field names and labels for shared dependent field' do
        nested_field_l2 = double('NestedFieldL2', label: 'Shared Dep-2', name: 'shared_dep_dd2', fields: [])
        nested_field_l3 = double('NestedFieldL3', label: 'Shared Dep-3', name: 'shared_dep_dd3')
        allow(nested_field_l2).to receive(:fields).and_return([nested_field_l3])

        dependent_shared_field = double('DependentSharedField',
          label: 'Shared Dep-1',
          name: 'shared_dep_dd1',
          field_type: 'nested',
          deleted: false,
          fields: [nested_field_l2]
        )

        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('dep-shared-field-uuid')
          .and_return(dependent_shared_field)

        field_options = { 'source_id' => '6', 'field_id' => 'dep-shared-field-uuid' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result).to include(field_name: 'Shared Dep-1')
        expect(result[:dep_dd_label]).to eq({
          level1: 'Shared Dep-1',
          level2: 'Shared Dep-2',
          level3: 'Shared Dep-3'
        })
        expect(result[:dep_dd_name]).to eq({
          level1: 'shared_dep_dd1',
          level2: 'shared_dep_dd2',
          level3: 'shared_dep_dd3'
        })
      end

      it 'returns empty hash when shared field is not found' do
        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('non-existent-uuid')
          .and_return(nil)

        field_options = { 'source_id' => '6', 'field_id' => 'non-existent-uuid' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result).to eq({})
      end

      it 'returns nested field labels for multi-level dependent shared fields' do
        level3_field = double('Level3Field', label: 'Third Level', name: 'third_level')
        level2_field = double('Level2Field', label: 'Second Level', name: 'second_level')

        # Ensure the nested fields chain properly
        allow(level2_field).to receive(:fields).and_return([level3_field])

        root_field = double('RootField',
          label: 'First Level',
          name: 'first_level',
          field_type: 'nested',
          deleted: false,
          fields: [level2_field]
        )

        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('test-uuid-nested')
          .and_return(root_field)

        field_options = { 'source_id' => '6', 'field_id' => 'test-uuid-nested' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result[:dep_dd_label][:level2]).to eq('Second Level')
        expect(result[:dep_dd_label][:level3]).to eq('Third Level')
      end

      it 'returns nested field names for multi-level dependent shared fields' do
        level3_field = double('Level3Field', label: 'L3', name: 'level_three_name')
        level2_field = double('Level2Field', label: 'L2', name: 'level_two_name')

        # Ensure the nested fields chain properly
        allow(level2_field).to receive(:fields).and_return([level3_field])

        root_field = double('RootField',
          label: 'L1',
          name: 'level_one_name',
          field_type: 'nested',
          deleted: false,
          fields: [level2_field]
        )

        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('test-uuid-names')
          .and_return(root_field)

        field_options = { 'source_id' => '6', 'field_id' => 'test-uuid-names' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result[:dep_dd_name][:level2]).to eq('level_two_name')
        expect(result[:dep_dd_name][:level3]).to eq('level_three_name')
      end

      it 'returns nil for level2 and level3 when shared field has no nested fields' do
        # Single-level field (no nested fields) - fields array is empty
        root_field = double('RootField',
          label: 'Single Level',
          name: 'single_level',
          field_type: 'custom_dropdown',
          deleted: false
        )

        # Explicitly stub fields to return empty array
        allow(root_field).to receive(:fields).and_return([])

        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('single-level-uuid')
          .and_return(root_field)

        field_options = { 'source_id' => '6', 'field_id' => 'single-level-uuid' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result[:field_name]).to eq('Single Level')
        expect(result[:dep_dd_label][:level1]).to eq('Single Level')
        expect(result[:dep_dd_label][:level2]).to be_nil
        expect(result[:dep_dd_label][:level3]).to be_nil
        expect(result[:dep_dd_name][:level1]).to eq('single_level')
        expect(result[:dep_dd_name][:level2]).to be_nil
        expect(result[:dep_dd_name][:level3]).to be_nil
      end

      it 'returns nil for level3 when shared field has only 2 levels' do
        # Two-level field (has level2 but no level3)
        level2_field = double('Level2Field', label: 'Level Two', name: 'level_two')

        # Explicitly stub fields on level2 to return empty array (no level3)
        allow(level2_field).to receive(:fields).and_return([])

        root_field = double('RootField',
          label: 'Level One',
          name: 'level_one',
          field_type: 'nested',
          deleted: false
        )

        # Stub fields on root to return array with level2_field
        allow(root_field).to receive(:fields).and_return([level2_field])

        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field)
          .with('two-level-uuid')
          .and_return(root_field)

        field_options = { 'source_id' => '6', 'field_id' => 'two-level-uuid' }
        result = fields_module.level_label_dep_dd(field_options)

        expect(result[:dep_dd_label][:level1]).to eq('Level One')
        expect(result[:dep_dd_label][:level2]).to eq('Level Two')
        expect(result[:dep_dd_label][:level3]).to be_nil
        expect(result[:dep_dd_name][:level1]).to eq('level_one')
        expect(result[:dep_dd_name][:level2]).to eq('level_two')
        expect(result[:dep_dd_name][:level3]).to be_nil
      end
    end

    context 'when itsm_custom_object_shared_fields feature flag is disabled' do
      before do
        allow(Account.current).to receive(:itsm_custom_object_shared_fields?).and_return(false)
        # Ensure mock is still active for existing fields
        allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field) do |field_id, **_options|
          mock_reference_form.fields.detect { |f| f.id == field_id && !f.deleted }
        end
        # Allow real methods to run (override outer before block stubs)
        allow(fields_module).to receive(:list_dd_choice).and_call_original
        allow(fields_module).to receive(:label_for_dd).and_call_original
      end

      it '#list_dropdown_fields returns empty fields (prevents new field creation)' do
        result = fields_module.list_dropdown_fields(:service_catalog_shared_fields)
        expect(result).to eq({ fields: [] })
      end

      it '#list_dd_choice still works for existing fields' do
        field_options = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-1' }
        result = fields_module.list_dd_choice(field_options)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result.first).to include(id: 'choice-1', value: 'First choice')
      end

      it '#label_for_dd still works for existing fields' do
        field_param = { 'source_id' => '6', 'field_id' => 'shared-field-uuid-1' }
        result = fields_module.label_for_dd(field_param)
        expect(result).to eq({ field_name: 'Test Shared Drop', is_custom: true })
      end
    end
  end
end
