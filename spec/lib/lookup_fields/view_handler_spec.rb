# frozen_string_literal: true
require 'spec_helper'

RSpec.describe LookupFields::ViewHandler, type: :unit do
  describe 'get_datasource_value' do
    it 'routes to ITAM handler for ITAM datasource and calls lookup_value' do
      sample_object_id = Faker::Number.number(digits: 1).to_i
      expect(LookupFields::ItamEntitiesHandler).to receive(:lookup_value).with(sample_object_id, :itam_assets)
      described_class.get_datasource_value(LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN[:itam_assets], sample_object_id)
    end
  end

  describe '#translated_data_sources_based_on_controller' do
    let(:expected_translated_sources) { { 1 => 'Location', 2 => 'Requester' } }
    let(:data_sources_without_assets) do
      LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS.map do |ds|
        [ds[0], ds[3].constantize.translated_key(ds[1].to_s)]
      end
    end
    let(:itam_data_sources) do
      [
        ['d42_inventory', I18n.t('lookup_fields.data_src.d42_inventory')],
        [11, I18n.t('lookup_fields.data_src.itam_business_services')]
      ]
    end

    before(:each) do
      @account.enable_itam_powered_from_device42!
      @account.features.hardware_asset_management.create
      allow(described_class).to receive(:translated_data_sources).and_return(expected_translated_sources)
    end

    after(:each) do
      @account.clear_itam_powered_from_device42!
      @account.features.hardware_asset_management.destroy
    end

    context 'when controller_name is not Catalog::ItemsController' do
      it 'should call translated_data_sources and return its result' do
        result = described_class.translated_data_sources_based_on_controller('OtherController')

        expect(described_class).to have_received(:translated_data_sources).with(nil)
        expect(result).to eq(expected_translated_sources)
      end
    end

    context 'when all conditions are met (itam_powered_from_d42? is true, controller is Catalog::ItemsController, has CMDB access)' do
      it 'should return data sources without assets plus ITAM data sources' do
        result = described_class.translated_data_sources_based_on_controller('Catalog::ItemsController')

        expected_result = Hash[data_sources_without_assets + itam_data_sources]
        expect(result).to eq(expected_result)
        expect(described_class).not_to have_received(:translated_data_sources)
      end

      it 'should include d42_inventory and itam_business_services keys in the result' do
        result = described_class.translated_data_sources_based_on_controller('Catalog::ItemsController')

        expect(result).to have_key('d42_inventory')
        expect(result).to have_key(11)
      end

      it 'should include all keys from DATA_SOURCES_WITHOUT_ASSETS' do
        result = described_class.translated_data_sources_based_on_controller('Catalog::ItemsController')

        LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS.each do |ds|
          expect(result).to have_key(ds[0])
        end
      end
    end
  end

  describe '#business_object_filter_choices' do
    before do
      stub_const('FIELD_TYPES', {
        auto_complete: 'AUTO_COMPLETE',
        dropdown: 'DROPDOWN',
        section: 'SECTION',
        relationship: 'RELATIONSHIP',
        text: 'TEXT',
        number: 'NUMBER',
        date_time: 'DATE_TIME'
      })
      stub_const('FIELD_OPTIONS_FIELD_TYPE', {
        auto_complete: 1,
        drop_down: 2,
        dependent_dd: 3,
        category_dep_dd: 4
      })
      stub_const('LOOKUP_ID_BY_NAME', { location: 6, requester: 1, agent: 2, department: 3 })
      stub_const('LOOKUP_NAME_BY_ID', { 6 => :location, 1 => :requester, 2 => :agent, 3 => :department })
      stub_const('DD_SOURCE_ID_BY_NAME', { ticket: 0, service_catalog_shared_fields: 6 })
      stub_const('DD_SOURCE_NAME_BY_ID', { 0 => :ticket, 6 => :service_catalog_shared_fields })

      allow(described_class).to receive(:fetch_filter_choice).and_return([])
      account = double('Account', itsm_custom_object_shared_fields?: true)
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when filter is a CO dropdown field (AUTO_COMPLETE type, field_type=2) with choices' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '2', 'source_id' => '6' },
          'choices' => [
            { 'id' => 'uuid-1', 'value' => 'Choice A' },
            { 'id' => 'uuid-2', 'value' => 'Choice B' }
          ]
        }
      end

      it 'populates filter_choice from choices' do
        result = described_class.send(:business_object_filter_choices, filter, :service_catalog_shared_fields, 'service_catalog')
        expect(result['uuid-1']).to eq('Choice A')
        expect(result['uuid-2']).to eq('Choice B')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a CO dropdown field (DROPDOWN type, field_type=2) with choices' do
      let(:filter) do
        {
          'type' => 'DROPDOWN',
          'field_options' => { 'field_type' => '2', 'source_id' => '0' },
          'choices' => [
            { 'id' => 1, 'value' => 'Open' },
            { 'id' => 2, 'value' => 'Closed' }
          ]
        }
      end

      it 'populates filter_choice from choices' do
        result = described_class.send(:business_object_filter_choices, filter, :ticket, 'service_catalog')
        expect(result[1]).to eq('Open')
        expect(result[2]).to eq('Closed')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a dependent BO field (field_type=3) with choices' do
      let(:filter) do
        {
          'type' => 'SECTION',
          'field_options' => { 'field_type' => '3', 'source_id' => '0' },
          'choices' => [
            { 'id' => 10, 'value' => 'Level 1' },
            { 'id' => 20, 'value' => 'Level 2' }
          ]
        }
      end

      it 'populates filter_choice from choices' do
        result = described_class.send(:business_object_filter_choices, filter, :ticket, 'service_catalog')
        expect(result[10]).to eq('Level 1')
        expect(result[20]).to eq('Level 2')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a category dependent BO field (field_type=4) with choices' do
      let(:filter) do
        {
          'type' => 'SECTION',
          'field_options' => { 'field_type' => '4', 'source_id' => '0' },
          'choices' => [
            { 'id' => 100, 'value' => 'Category A' }
          ]
        }
      end

      it 'populates filter_choice from choices' do
        result = described_class.send(:business_object_filter_choices, filter, :ticket, 'service_catalog')
        expect(result[100]).to eq('Category A')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a Location lookup field (AUTO_COMPLETE, field_type=1, source_id=6)' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '1', 'source_id' => '6' },
          'choices' => nil
        }
      end

      it 'does NOT populate filter_choice from choices and avoids nil entries' do
        cmdb_locations = double('cmdb_locations')
        allow(cmdb_locations).to receive(:pluck).with(:id, :name).and_return([[1, 'HQ'], [2, 'Branch']])
        account = double('Account', cmdb_locations: cmdb_locations, itsm_custom_object_shared_fields?: true)
        allow(Account).to receive(:current).and_return(account)

        result = described_class.send(:business_object_filter_choices, filter, :location, 'service_catalog')
        expect(result).not_to have_key(nil)
        expect(result[1]).to eq('HQ')
        expect(result[2]).to eq('Branch')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a Location lookup field with location_tree choices that are hashes' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '1', 'source_id' => '6' },
          'choices' => [
            { 'id' => nil, 'name' => 'Root', 'children' => [] }
          ]
        }
      end

      it 'does NOT iterate over choices since co_dropdown_field? is false for field_type=1' do
        cmdb_locations = double('cmdb_locations')
        allow(cmdb_locations).to receive(:pluck).with(:id, :name).and_return([[1, 'HQ']])
        account = double('Account', cmdb_locations: cmdb_locations, itsm_custom_object_shared_fields?: true)
        allow(Account).to receive(:current).and_return(account)

        result = described_class.send(:business_object_filter_choices, filter, :location, 'service_catalog')
        expect(result).not_to have_key(nil)
        expect(result).not_to have_key('')
        expect(result[1]).to eq('HQ')
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a CO dropdown field with empty choices' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '2', 'source_id' => '6' },
          'choices' => []
        }
      end

      it 'does not iterate and returns empty filter_choice with only choices key' do
        result = described_class.send(:business_object_filter_choices, filter, :service_catalog_shared_fields, 'service_catalog')
        expect(result.keys).to eq(['choices'])
        expect(result['choices']).to eq([])
      end
    end

    context 'when filter is a CO dropdown field with nil choices' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '2', 'source_id' => '6' },
          'choices' => nil
        }
      end

      it 'does not iterate and returns empty filter_choice with only choices key' do
        result = described_class.send(:business_object_filter_choices, filter, :service_catalog_shared_fields, 'service_catalog')
        expect(result.keys).to eq(['choices'])
        expect(result['choices']).to eq([])
      end
    end

    context 'when source_type is :location' do
      let(:filter) do
        {
          'type' => 'AUTO_COMPLETE',
          'field_options' => { 'field_type' => '1', 'source_id' => '6' },
          'choices' => nil
        }
      end

      it 'merges cmdb_locations into filter_choice' do
        cmdb_locations = double('cmdb_locations')
        allow(cmdb_locations).to receive(:pluck).with(:id, :name).and_return([[10, 'Office A'], [20, 'Office B']])
        account = double('Account', cmdb_locations: cmdb_locations, itsm_custom_object_shared_fields?: true)
        allow(Account).to receive(:current).and_return(account)

        result = described_class.send(:business_object_filter_choices, filter, :location, 'service_catalog')
        expect(result[10]).to eq('Office A')
        expect(result[20]).to eq('Office B')
      end
    end

    context 'when source_type is not :location and not a dropdown field' do
      let(:filter) do
        {
          'type' => 'TEXT',
          'field_options' => { 'field_type' => '0' },
          'choices' => nil
        }
      end

      it 'returns only the choices key from fetch_filter_choice' do
        result = described_class.send(:business_object_filter_choices, filter, '', 'service_catalog')
        expect(result.keys).to eq(['choices'])
        expect(result['choices']).to eq([])
      end
    end

    context 'when fetch_filter_choice returns populated choices' do
      let(:filter) do
        {
          'type' => 'NUMBER',
          'field_options' => { 'field_type' => '0' },
          'choices' => nil
        }
      end
      let(:fetch_result) { [{ name: 'enter_input', label: 'Enter number', type: 'NUMBER', choices: [] }] }

      it 'sets the choices key from fetch_filter_choice result' do
        allow(described_class).to receive(:fetch_filter_choice).and_return(fetch_result)
        result = described_class.send(:business_object_filter_choices, filter, '', 'service_catalog')
        expect(result['choices']).to eq(fetch_result)
      end
    end
  end

  describe '#set_form_fields' do
    let(:draft_item) { double('Catalog::Item', all_agent_fields: [double('field1'), double('field2')]) }
    let(:published_item) { double('Catalog::Item', all_agent_fields: [double('field1'), double('field2')]) }
    let(:active_scope) { double('active_scope') }
    let(:catalog_items) { double('catalog_items') }
    let(:account) { double('Account', catalog_items: catalog_items) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(catalog_items).to receive(:active).and_return(active_scope)
      stub_const('LookupFields::Constants::CUSTOM_LOOKUP_SUPPORTED_MODULES_MAPPING', {
        'ticket' => -> { true },
        'change' => -> { true }
      })
      allow(account).to receive(:custom_lookup_supported_for?).and_return(false)
    end

    context 'when catalog item is in draft state' do
      it 'loads the item using the active scope so draft items are found' do
        allow(active_scope).to receive(:find_by).with(id: 42).and_return(draft_item)

        described_class.send(:set_form_fields, 'service_catalog', '42', nil, nil)

        expect(catalog_items).to have_received(:active)
        expect(described_class.instance_variable_get(:@service_item)).to eq(draft_item)
        expect(described_class.instance_variable_get(:@form_fields)).to eq(draft_item.all_agent_fields)
      end
    end

    context 'when catalog item is published' do
      it 'loads the item using the active scope' do
        allow(active_scope).to receive(:find_by).with(id: 99).and_return(published_item)

        described_class.send(:set_form_fields, 'service_catalog', '99', nil, nil)

        expect(catalog_items).to have_received(:active)
        expect(described_class.instance_variable_get(:@service_item)).to eq(published_item)
        expect(described_class.instance_variable_get(:@form_fields)).to eq(published_item.all_agent_fields)
      end
    end

    context 'when catalog item does not exist (deleted)' do
      it 'returns nil service_item and empty form_fields' do
        allow(active_scope).to receive(:find_by).with(id: 0).and_return(nil)

        described_class.send(:set_form_fields, 'service_catalog', '0', nil, nil)

        expect(described_class.instance_variable_get(:@service_item)).to be_nil
        expect(described_class.instance_variable_get(:@form_fields)).to be_nil
      end
    end
  end

  describe '#co_dropdown_field?' do
    before do
      stub_const('FIELD_TYPES', { auto_complete: 'AUTO_COMPLETE', dropdown: 'DROPDOWN', section: 'SECTION' })
      stub_const('FIELD_OPTIONS_FIELD_TYPE', { auto_complete: 1, drop_down: 2, dependent_dd: 3, category_dep_dd: 4 })
    end

    it 'returns true for AUTO_COMPLETE type with field_type=2 (drop_down)' do
      filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be true
    end

    it 'returns true for DROPDOWN type with field_type=2 (drop_down)' do
      filter = { 'type' => 'DROPDOWN', 'field_options' => { 'field_type' => '2' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be true
    end

    it 'returns false for AUTO_COMPLETE type with field_type=1 (auto_complete/lookup)' do
      filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '1' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be false
    end

    it 'returns false for AUTO_COMPLETE type with field_type=3 (dependent_dd)' do
      filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '3' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be false
    end

    it 'returns false for SECTION type even with field_type=2' do
      filter = { 'type' => 'SECTION', 'field_options' => { 'field_type' => '2' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be false
    end

    it 'returns false for TEXT type' do
      filter = { 'type' => 'TEXT', 'field_options' => { 'field_type' => '2' } }
      expect(described_class.send(:co_dropdown_field?, filter)).to be false
    end
  end

  describe '#dependent_bo_field?' do
    before do
      stub_const('FIELD_OPTIONS_FIELD_TYPE', { auto_complete: 1, drop_down: 2, dependent_dd: 3, category_dep_dd: 4 })
    end

    it 'returns true for field_type=3 (dependent_dd)' do
      filter = { 'field_options' => { 'field_type' => '3' } }
      expect(described_class.send(:dependent_bo_field?, filter)).to be true
    end

    it 'returns true for field_type=4 (category_dep_dd)' do
      filter = { 'field_options' => { 'field_type' => '4' } }
      expect(described_class.send(:dependent_bo_field?, filter)).to be true
    end

    it 'returns false for field_type=2 (drop_down)' do
      filter = { 'field_options' => { 'field_type' => '2' } }
      expect(described_class.send(:dependent_bo_field?, filter)).to be false
    end

    it 'returns false for field_type=1 (auto_complete)' do
      filter = { 'field_options' => { 'field_type' => '1' } }
      expect(described_class.send(:dependent_bo_field?, filter)).to be false
    end

    it 'returns false when field_type is nil' do
      filter = { 'field_options' => { 'field_type' => nil } }
      expect(described_class.send(:dependent_bo_field?, filter)).to be false
    end
  end

  describe '#business_object_filters_values' do
    before do
      stub_const('FIELD_TYPES', {
        auto_complete: 'AUTO_COMPLETE',
        dropdown: 'DROPDOWN',
        section: 'SECTION',
        relationship: 'RELATIONSHIP',
        text: 'TEXT',
        number: 'NUMBER',
        date_time: 'DATE_TIME'
      })
      stub_const('FIELD_OPTIONS_FIELD_TYPE', {
        auto_complete: 1,
        drop_down: 2,
        dependent_dd: 3,
        category_dep_dd: 4
      })
      stub_const('LOOKUP_ID_BY_NAME', { location: 6, requester: 1, agent: 2, department: 3 })
      stub_const('LOOKUP_NAME_BY_ID', { 6 => :location, 1 => :requester, 2 => :agent, 3 => :department })
      stub_const('DD_SOURCE_ID_BY_NAME', { ticket: 0, service_catalog_shared_fields: 6 })
      stub_const('DD_SOURCE_NAME_BY_ID', { 0 => :ticket, 6 => :service_catalog_shared_fields })
      stub_const('NOT_SUPPORTED_FIELDS', %w[DATE DATE_TIME PARAGRAPH])

      allow(described_class).to receive(:link_generator).and_return('/test')
      allow(described_class).to receive(:autocomplete_value).and_return(false)
      allow(described_class).to receive(:business_object_filter_choices).and_return({ 'choices' => [] })
    end

    context 'when lego_object has a CO dropdown field (field_type=2, source_id=6)' do
      let(:lego_object) do
        {
          'fields' => [
            {
              'name' => 'shared_dd',
              'type' => 'AUTO_COMPLETE',
              'visible' => true,
              'field_options' => { 'field_type' => '2', 'source_id' => '6' },
              'choices' => [{ 'id' => 'uuid-1', 'value' => 'Choice A' }]
            }
          ]
        }
      end

      it 'resolves source_type from DD_SOURCE_NAME_BY_ID for dropdown fields' do
        expect(described_class).to receive(:business_object_filter_choices)
          .with(anything, :service_catalog_shared_fields, 'service_catalog')
          .and_return({ 'choices' => [] })
        described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
      end
    end

    context 'when lego_object has a Location lookup field (field_type=1, source_id=6)' do
      let(:lego_object) do
        {
          'fields' => [
            {
              'name' => 'location_field',
              'type' => 'AUTO_COMPLETE',
              'visible' => true,
              'field_options' => { 'field_type' => '1', 'source_id' => '6' },
              'choices' => nil
            }
          ]
        }
      end

      it 'resolves source_type from LOOKUP_NAME_BY_ID for lookup fields' do
        expect(described_class).to receive(:business_object_filter_choices)
          .with(anything, :location, 'service_catalog')
          .and_return({ 'choices' => [] })
        described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
      end
    end

    context 'when lego_object has a dependent dropdown field (field_type=3)' do
      let(:lego_object) do
        {
          'fields' => [
            {
              'name' => 'dep_dd',
              'type' => 'SECTION',
              'visible' => true,
              'field_options' => { 'field_type' => '3', 'source_id' => '0' },
              'choices' => [{ 'id' => 1, 'value' => 'L1' }],
              'fields' => [],
              'meta' => {}
            }
          ]
        }
      end

      it 'resolves source_type from DD_SOURCE_NAME_BY_ID for dependent dropdown fields' do
        expect(described_class).to receive(:business_object_filter_choices)
          .with(anything, :ticket, 'service_catalog')
          .and_return({ 'choices' => [] })
        described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
      end

      it 'sets field_type to nested_field for dependent fields' do
        result = described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
        expect(result.first[:field_type]).to eq('nested_field')
      end
    end

    context 'when field is not visible' do
      let(:lego_object) do
        {
          'fields' => [
            {
              'name' => 'hidden_field',
              'type' => 'TEXT',
              'visible' => false,
              'field_options' => { 'field_type' => '0' }
            }
          ]
        }
      end

      it 'returns nil for non-visible fields' do
        result = described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
        expect(result.compact).to be_empty
      end
    end

    context 'when field type is not supported (DATE_TIME)' do
      let(:lego_object) do
        {
          'fields' => [
            {
              'name' => 'datetime_field',
              'type' => 'DATE_TIME',
              'visible' => true,
              'field_options' => { 'field_type' => '0' }
            }
          ]
        }
      end

      it 'returns nil for unsupported field types' do
        result = described_class.send(:business_object_filters_values, lego_object, 'service_catalog')
        expect(result.compact).to be_empty
      end
    end
  end

  describe '#bo_filter_dropdown_choices?' do
    before do
      stub_const('FIELD_TYPES', { auto_complete: 'AUTO_COMPLETE', dropdown: 'DROPDOWN', section: 'SECTION' })
      stub_const('FIELD_OPTIONS_FIELD_TYPE', { auto_complete: 1, drop_down: 2, dependent_dd: 3, category_dep_dd: 4 })
      stub_const('DD_SOURCE_NAME_BY_ID', { 0 => :ticket, 6 => :service_catalog_shared_fields })
    end

    context 'when flag is ON' do
      before do
        account = double('Account', itsm_custom_object_shared_fields?: true)
        allow(Account).to receive(:current).and_return(account)
      end

      it 'returns true for CO dropdown field with choices' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2', 'source_id' => '6' }, 'choices' => [{ 'id' => 1, 'value' => 'A' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 6)).to be true
      end

      it 'returns true for dependent BO field with choices' do
        filter = { 'type' => 'SECTION', 'field_options' => { 'field_type' => '3', 'source_id' => '0' }, 'choices' => [{ 'id' => 1, 'value' => 'A' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 0)).to be true
      end

      it 'returns false for Location lookup field (field_type=1) even with choices' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '1', 'source_id' => '6' }, 'choices' => [{ 'id' => nil, 'name' => 'Root' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 6)).to be false
      end

      it 'returns false when choices are empty' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2', 'source_id' => '6' }, 'choices' => [] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 6)).to be false
      end
    end

    context 'when flag is OFF' do
      before do
        account = double('Account', itsm_custom_object_shared_fields?: false)
        allow(Account).to receive(:current).and_return(account)
      end

      it 'returns true for ticket dropdown (source_id=0) with choices' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2', 'source_id' => '0' }, 'choices' => [{ 'id' => 1, 'value' => 'Open' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 0)).to be true
      end

      it 'returns false for service_catalog_shared_fields source_id=6 to avoid Location collision' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2', 'source_id' => '6' }, 'choices' => [{ 'id' => 1, 'value' => 'A' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 6)).to be false
      end

      it 'returns false for Location lookup field with source_id=6' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '1', 'source_id' => '6' }, 'choices' => [{ 'id' => nil, 'name' => 'Root' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 6)).to be false
      end

      it 'returns false when source_id is not in DD_SOURCE_NAME_BY_ID' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '1', 'source_id' => '99' }, 'choices' => [{ 'id' => 1, 'value' => 'A' }] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 99)).to be false
      end

      it 'returns false when choices are empty' do
        filter = { 'type' => 'AUTO_COMPLETE', 'field_options' => { 'field_type' => '2', 'source_id' => '0' }, 'choices' => [] }
        expect(described_class.send(:bo_filter_dropdown_choices?, filter, 0)).to be false
      end
    end
  end
end
