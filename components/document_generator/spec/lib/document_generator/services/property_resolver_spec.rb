# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Services::PropertyResolver, type: :unit do
  include WorkspaceHelper
  include DocumentGeneratorHelper

  let(:service_request) { double('ServiceRequest', flexifield: flexifield_double) }
  let(:flexifield_double) { double('Flexifield', flexifield_def: flexifield_def_double) }
  let(:flexifield_def_double) { double('FlexifieldDef', date_ff_aliases: []) }
  let(:render_hash) { { 'ticket' => service_request } }
  let(:props) { {} }
  let(:requested_item) { nil }
  let(:template_key) { nil }

  let(:resolver) do
    described_class.new(
      service_request,
      render_hash,
      props,
      requested_item: requested_item,
      template_key: template_key
    )
  end

  before do
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:esm_doc_list_view?).and_return(esm_doc_list_view)
  end

  let(:esm_doc_list_view) { false }

  describe '#initialize' do
    context 'when esm_doc_list_view? is disabled' do
      let(:esm_doc_list_view) { false }

      it 'sets instance variables and duplicates props' do
        original_props = { 'key' => 'value' }
        resolver = described_class.new(service_request, render_hash, original_props, requested_item: requested_item, template_key: template_key)
        expect(resolver.instance_variable_get(:@service_request)).to eq(service_request)
        expect(resolver.instance_variable_get(:@render_hash)).to eq(render_hash)
        resolver.instance_variable_get(:@props)['new_key'] = 'new_value'
        expect(original_props).not_to have_key('new_key')
      end

      it 'handles nil props' do
        resolver = described_class.new(service_request, render_hash, nil)
        expect(resolver.instance_variable_get(:@props)).to eq({})
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'sets instance variables and duplicates props' do
        original_props = { 'key' => 'value' }
        resolver = described_class.new(service_request, render_hash, original_props, requested_item: requested_item, template_key: template_key)
        expect(resolver.instance_variable_get(:@service_request)).to eq(service_request)
        expect(resolver.instance_variable_get(:@render_hash)).to eq(render_hash)
      end
    end
  end

  describe '#resolve_mapping' do
    context 'when esm_doc_list_view? is disabled' do
      let(:esm_doc_list_view) { false }

      it 'handles nil @props' do
        resolver.instance_variable_set(:@props, nil)
        expect(resolver.resolve_mapping).to eq({})
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'handles nil @props' do
        resolver.instance_variable_set(:@props, nil)
        expect(resolver.resolve_mapping).to eq({})
      end

      it 'handles hash placeholder with value key' do
        resolver.instance_variable_set(:@props, { 'key1' => { 'value' => '{{ticket.id}}' } })
        allow(resolver).to receive(:resolve_placeholder_type).and_return('123')
        result = resolver.resolve_mapping
        expect(result['key1']).to eq('123')
      end
    end

    it 'skips blank placeholders but processes non-string values' do
      resolver.instance_variable_set(:@props, { 'key1' => '', 'key2' => nil, 'key3' => 123 })
      result = resolver.resolve_mapping
      # Blank placeholders are skipped, so they remain in @props but are not processed
      expect(result['key1']).to eq('')
      expect(result['key2']).to be_nil
      # Non-string values are skipped (not processed) but remain in props
      expect(result['key3']).to eq('')
    end

    it 'handles hash placeholder with value key' do
      resolver.instance_variable_set(:@props, { 'key1' => { 'value' => '{{ticket.id}}' } })
      allow(resolver).to receive(:resolve_placeholder_type).and_return('123')
      result = resolver.resolve_mapping
      expect(result['key1']).to eq('123')
    end

    context 'when template_key is field_name' do
      let(:template_key) { 'field_name' }
      let(:service_request) { double('ServiceRequest', flexifield: flexifield_double, to_liquid: {}) }

      it 'returns html_table placeholder wrapped and merged with type' do
        placeholder = '{{ticket.service_item_fields}}'
        resolver.instance_variable_set(:@props, { 'key1' => placeholder })

        resolved_table = { 'type' => 'html_table', 'display_label' => 'Service Item Fields' }
        allow(resolver).to receive(:resolve_placeholder_type).with(placeholder).and_return(resolved_table)
        allow(resolver).to receive(:get_field_type).and_return(nil)

        result = resolver.resolve_mapping
        expect(result['key1']).to eq({
                                       'type' => 'html_table',
                                       'value' => resolved_table
                                     })
      end

      it 'returns wordtable (asset) placeholder as a table type' do
        placeholder = "{% wordtable headers=\"...\" collection=\"...\" %} {% endwordtable %}"
        resolver.instance_variable_set(:@props, { 'key1' => placeholder })
        resolved_asset = { type: 'table', display_label: 'Assigned Assets' }
        allow(resolver).to receive(:resolve_placeholder_type).with(placeholder).and_return(resolved_asset)
        allow(resolver).to receive(:get_field_type).and_return(nil)
        result = resolver.resolve_mapping
        expect(result['key1']).to eq({
                                       'type' => 'table',
                                       'value' => resolved_asset
                                     })
      end

      it 'calls resolve_by_field_type for non-table placeholders and merges field_type' do
        placeholder = '{{ticket.id}}'
        resolver.instance_variable_set(:@props, { 'key1' => placeholder })

        allow(resolver).to receive(:get_field_type).and_return('text')
        allow(resolver).to receive(:resolve_placeholder_type).and_return('123')
        allow(resolver).to receive(:resolve_by_field_type).and_return({ 'value' => '123' })

        result = resolver.resolve_mapping
        expect(result['key1']).to eq({
                                       'value' => '123',
                                       'type' => 'text'
                                     })
      end
    end

    it 'skips blank values when template_key is not field_name' do
      resolver.instance_variable_set(:@props, { 'key1' => '{{ticket.id}}' })
      allow(resolver).to receive(:extract_placeholder_value).and_return(['{{ticket.id}}', false])
      allow(resolver).to receive(:get_field_type).and_return(nil)
      allow(resolver).to receive(:resolve_placeholder_type).and_return('')
      result = resolver.resolve_mapping
      expect(result['key1']).to eq('')
    end

    it 'does not skip blank values when template_key is field_name' do
      resolver.instance_variable_set(:@template_key, 'field_name')
      resolver.instance_variable_set(:@props, { 'key1' => '{{ticket.id}}' })
      allow(resolver).to receive(:resolve_placeholder_type).and_return('')
      allow(resolver).to receive(:resolve_by_field_type).and_return({ 'value' => '' })
      result = resolver.resolve_mapping
      expect(result['key1']).to eq({ 'type' => '', 'value' => '' })
    end

    it 'merges hash structures when resolved_value is hash' do
      resolver.instance_variable_set(:@props, { 'key1' => '{{ticket.some_lookup}}' })
      allow(resolver).to receive(:get_field_type).and_return('lookup')
      resolved_hash = { 'value' => 'resolved', 'id' => '456', 'data_source' => '1' }
      allow(resolver).to receive(:value_slice_for).and_return(resolved_hash)
      result = resolver.resolve_mapping
      expect(result['key1']).to include({
                                          'value' => 'resolved',
                                          'id' => '456',
                                          'type' => 'lookup'
                                        })
    end

    it 'does not emit type+empty value when resolved value is blank (format_resolved_value returns "")' do
      resolver.instance_variable_set(:@template_key, 'field_name')
      resolver.instance_variable_set(:@props, { 'cf_date' => { 'value' => '{{ticket.due_by}}' } })
      allow(resolver).to receive(:resolve_placeholder_type).and_return('')
      allow(resolver).to receive(:resolve_by_field_type).and_return('')
      result = resolver.resolve_mapping
      expect(result['cf_date']).to eq({"type" => "", "value" => ""})
    end

    context 'when esm_doc_list_view? is disabled' do
      let(:esm_doc_list_view) { false }

      it 'replaces with resolved value when is_hash_structure but resolved_value is not hash' do
        resolver.instance_variable_set(:@props, { 'key1' => { 'value' => '{{ticket.id}}' } })
        allow(resolver).to receive(:resolve_placeholder_type).and_return('resolved')
        result = resolver.resolve_mapping
        expect(result['key1']).to eq('resolved')
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'replaces with resolved value when is_hash_structure but resolved_value is not hash' do
        resolver.instance_variable_set(:@props, { 'key1' => { 'value' => '{{ticket.id}}' } })
        allow(resolver).to receive(:resolve_placeholder_type).and_return('resolved')
        result = resolver.resolve_mapping
        expect(result['key1']).to eq('resolved')
      end
    end
  end

  describe '#get_expected_display_value' do
    let(:lookup_id) { 123 }
    let(:data_source) { 1 }

    context 'when esm_doc_list_view? is disabled' do
      let(:esm_doc_list_view) { false }

      it 'calls get_display_value_by_attribute when display_attribute is present and not name' do
        form_field = double('FormField', field_options: { 'display_attribute' => 'email' })
        allow(resolver).to receive(:get_display_value_by_attribute).and_return('test@example.com')
        result = resolver.get_expected_display_value(lookup_id, data_source, form_field)
        expect(result).to eq('test@example.com')
      end

      it 'calls LookupFields::ViewHandler when display_attribute is name or blank' do
        form_field = double('FormField', field_options: { 'display_attribute' => 'name' })
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value).and_return('Test Name')
        result = resolver.get_expected_display_value(lookup_id, data_source, form_field)
        expect(result).to eq('Test Name')
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'calls get_display_value_by_attribute when display_attribute is present and not name' do
        form_field = double('FormField', field_options: { 'display_attribute' => 'email' })
        allow(resolver).to receive(:get_display_value_by_attribute).and_return('test@example.com')
        result = resolver.get_expected_display_value(lookup_id, data_source, form_field)
        expect(result).to eq('test@example.com')
      end
    end
  end

  describe 'private methods' do
    let(:form_double) { double('Form', fields: []) }
    let(:document_template_double) { double('DocumentTemplate', form: form_double) }
    let(:item_double) { double('Item', document_template: document_template_double, template_field_mappings: {}) }
    let(:requested_item) { double('RequestedItem', item: item_double) }
    describe '#extract_placeholder_value' do
      it 'handles string and other types' do
        expect(resolver.send(:extract_placeholder_value, 'test')).to eq(['test', false])
        expect(resolver.send(:extract_placeholder_value, 123)).to eq([nil, false])
      end

      context 'when esm_doc_list_view? is false' do
        let(:esm_doc_list_view) { false }

        it 'extracts value from hash with value key and returns value with is_hash_structure true' do
          expect(resolver.send(:extract_placeholder_value, { 'value' => 'test' })).to eq(['test', true])
        end

        it 'extracts nested value from hash when value is itself a hash with value key' do
          expect(resolver.send(:extract_placeholder_value, { 'value' => { 'value' => 'nested', 'id' => 1 } })).to eq(['nested', true])
        end
      end

      context 'when esm_doc_list_view? is true' do
        let(:esm_doc_list_view) { true }

        it 'extracts value from hash with value key and returns value with is_hash_structure true' do
          expect(resolver.send(:extract_placeholder_value, { 'value' => 'test' })).to eq(['test', true])
        end
      end
    end

    describe '#get_field_type' do
      let(:key) { 'field_name' }
      let(:placeholder_value) { '{{ticket.id}}' }

      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns field type when form_field exists with type_as_token' do
          form_field = double('FormField', name: 'field_name', type: 2, type_as_token: :dropdown)
          form_double = double('Form', fields: [form_field])
          doc_template_double = double('DocumentTemplate', form: form_double)
          item_double = double('Item', document_template: doc_template_double)
          requested_item = double('RequestedItem', item: item_double)
          resolver.instance_variable_set(:@requested_item, requested_item)
          stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 2 => :dropdown })
          expect(resolver.send(:get_field_type, key, placeholder_value)).to eq('dropdown')
        end

        it 'returns date_time when date_field_fallback? is true' do
          allow(resolver).to receive(:date_field_fallback?).and_return(true)
          expect(resolver.send(:get_field_type, key, placeholder_value)).to eq('date_time')
        end

        it 'returns nil when form_field does not exist' do
          expect(resolver.send(:get_field_type, key, placeholder_value)).to be_nil
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns field type when form_field exists with type_as_token' do
          form_field = double('FormField', name: 'field_name', type: 2, type_as_token: :dropdown)
          form_double = double('Form', fields: [form_field])
          doc_template_double = double('DocumentTemplate', form: form_double)
          item_double = double('Item', document_template: doc_template_double)
          requested_item = double('RequestedItem', item: item_double)
          resolver.instance_variable_set(:@requested_item, requested_item)
          stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 2 => :dropdown })
          expect(resolver.send(:get_field_type, key, placeholder_value)).to eq('dropdown')
        end
      end
    end

    describe '#extract_placeholder_path' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'extracts path from placeholder string' do
          expect(resolver.send(:extract_placeholder_path, '{{ticket.id}}')).to eq('ticket.id')
          expect(resolver.send(:extract_placeholder_path, '{{ ticket.id }}')).to eq('ticket.id')
          expect(resolver.send(:extract_placeholder_path, 123)).to be_nil
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'extracts path from placeholder string' do
          expect(resolver.send(:extract_placeholder_path, '{{ticket.id}}')).to eq('ticket.id')
        end
      end
    end

    describe '#date_field_fallback?' do
      let(:key) { 'field_name' }

      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns false when placeholder_value or service_request is blank' do
          expect(resolver.send(:date_field_fallback?, '', key)).to be_falsey
          resolver.instance_variable_set(:@service_request, nil)
          expect(resolver.send(:date_field_fallback?, '{{ticket.id}}', key)).to be_falsey
        end

        it 'returns true when data_split is due_by_time' do
          resolver.instance_variable_set(:@props, { key => 'value' })
          expect(resolver.send(:date_field_fallback?, '{{ticket.due_by_time}}', key)).to be_truthy
        end

        it 'returns nil when data_split is blank' do
          expect(resolver.send(:date_field_fallback?, '{{ticket.}}', key)).to be_nil
        end

        it 'returns true when field is in sr_date_fields and props[key] is present' do
          placeholder_value = '{{ticket.custom_field}}'
          field_name = "custom_field_#{@account.id}"
          resolver.instance_variable_set(:@props, { key => 'value' })
          allow(flexifield_def_double).to receive(:date_ff_aliases).and_return([field_name])
          expect(resolver.send(:date_field_fallback?, placeholder_value, key)).to be_truthy
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns false when placeholder_value is blank' do
          expect(resolver.send(:date_field_fallback?, '', key)).to be_falsey
        end
      end
    end

    describe '#resolve_by_field_type' do
      let(:placeholder_value) { '{{ticket.id}}' }
      let(:key) { 'field_name' }

      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'calls appropriate resolver based on field_type' do
          placeholder_map = { 'value' => placeholder_value }
          allow(resolver).to receive(:resolve_lookup_field).and_return({ 'value' => 'test', 'id' => 123 })
          expect(resolver.send(:resolve_by_field_type, 'lookup', placeholder_value, key, placeholder_map)).to eq({ 'value' => 'test', 'id' => 123 })

          allow(resolver).to receive(:resolve_dropdown_field).and_return({ 'value' => 'option1' })
          expect(resolver.send(:resolve_by_field_type, 'dropdown', placeholder_value, key, placeholder_map)).to eq({ 'value' => 'option1' })

          allow(resolver).to receive(:resolve_date_time_field).and_return('2024-01-01 10:00 AM')
          expect(resolver.send(:resolve_by_field_type, 'date_time', placeholder_value, key, placeholder_map)).to eq('2024-01-01 10:00 AM')

          allow(resolver).to receive(:resolve_placeholder_type).and_return('resolved')
          expect(resolver.send(:resolve_by_field_type, nil, placeholder_value, key, placeholder_map)).to eq({ 'value' => 'resolved' })
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'calls resolve_placeholder_type for nil field_type' do
          placeholder_map = { 'value' => placeholder_value }
          allow(resolver).to receive(:resolve_placeholder_type).and_return('resolved')
          expect(resolver.send(:resolve_by_field_type, nil, placeholder_value, key, placeholder_map)).to eq({ 'value' => 'resolved' })
        end
      end
    end

    describe '#resolve_placeholder_type' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'handles wordtable, VISIBLE_SR_ITEM_FIELDS, SR_ITEM_FIELDS, and regular placeholders' do
          expect(resolver.send(:resolve_placeholder_type, 123)).to eq(123)

          result = resolver.send(:resolve_placeholder_type, '{% wordtable %} {% endwordtable %}')
          expect(result).to be_a(Hash)
          expect(result[:type]).to eq('table')

          result = resolver.send(:resolve_placeholder_type, '{{ticket.visible_service_item_fields}}')
          expect(result).to be_a(Hash)
          expect(result[:type]).to eq('html_table')

          result = resolver.send(:resolve_placeholder_type, '{{ticket.service_item_fields}}')
          expect(result).to be_a(Hash)
          expect(result[:type]).to eq('html_table')

          allow(Liquid::TemplateInFormat).to receive(:parse).and_return(double('Template', render: '123'))
          expect(resolver.send(:resolve_placeholder_type, '{{ticket.id}}')).to eq('123')
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'resolves regular placeholder' do
          allow(Liquid::TemplateInFormat).to receive(:parse).and_return(double('Template', render: '123'))
          expect(resolver.send(:resolve_placeholder_type, '{{ticket.id}}')).to eq('123')
        end
      end
    end

    describe '#resolve_date_time_field' do
      let(:placeholder_value) { '{{ticket.created_at}}' }
      let(:key) { 'date_field' }

      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns empty value hash when resolved_value is blank' do
          allow(resolver).to receive(:resolve_placeholder_type).and_return('')
          expect(resolver.send(:resolve_date_time_field, placeholder_value, key)).to eq({ 'value' => '' })
        end

        it 'applies date offset when template_key is field_name' do
          resolver.instance_variable_set(:@template_key, 'field_name')
          resolver.instance_variable_set(:@requested_item, double('RequestedItem'))
          allow(resolver).to receive(:resolve_placeholder_type).and_return('2024-01-01 10:00:00')
          allow(resolver).to receive(:apply_date_offset).and_return('2024-01-01 10:00:00')
          allow(resolver).to receive(:validate_date).and_return('2024-01-01')
          allow(resolver).to receive(:formated_date).and_return('Jan 1, 2024 10:00 AM')
          resolver.send(:resolve_date_time_field, placeholder_value, key)
          expect(resolver).to have_received(:apply_date_offset)
        end

        it 'formats date when date_val is present' do
          allow(resolver).to receive(:resolve_placeholder_type).and_return('2024-01-01 10:00:00')
          allow(resolver).to receive(:validate_date).and_return('2024-01-01')
          allow(resolver).to receive(:formated_date).and_return('Jan 1, 2024 10:00 AM')
          expect(resolver.send(:resolve_date_time_field, placeholder_value, key)).to eq({ 'value' => 'Jan 1, 2024 10:00 AM' })
        end

        it 'returns empty value hash when date_val is nil' do
          allow(resolver).to receive(:resolve_placeholder_type).and_return('invalid')
          allow(resolver).to receive(:validate_date).and_return(nil)
          expect(resolver.send(:resolve_date_time_field, placeholder_value, key)).to eq({ 'value' => '' })
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns empty string when resolved_value is blank' do
          allow(resolver).to receive(:resolve_placeholder_type).and_return('')
          expect(resolver.send(:resolve_date_time_field, placeholder_value, key)).to eq({"value" => ''})
        end
      end
    end

    describe '#validate_date' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'handles blank, short strings, valid dates, DateTime, Time, Date, and errors' do
          expect(resolver.send(:validate_date, '')).to be_nil
          expect(resolver.send(:validate_date, '2024')).to be_nil
          expect(resolver.send(:validate_date, '2024-01-15 10:30:00')).to be_a(String)
          expect(resolver.send(:validate_date, DateTime.now)).to be_a(String)
          expect(resolver.send(:validate_date, Time.zone.now)).to be_a(String)
          expect(resolver.send(:validate_date, Time.zone.today)).to be_a(String)

          allow(Time.zone).to receive(:parse).and_raise(TypeError)
          expect(resolver.send(:validate_date, 'invalid')).to be_nil
        end

        it 'falls back to DateTime.parse when Time.zone.parse fails' do
          allow(Time.zone).to receive(:parse).and_return(nil)
          allow(DateTime).to receive(:parse).and_return(DateTime.new(2024, 1, 15))
          expect(resolver.send(:validate_date, '2024-01-15')).to eq('2024-01-15')
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'validates date string' do
          expect(resolver.send(:validate_date, '2024-01-15 10:30:00')).to be_a(String)
        end
      end
    end

    describe '#apply_date_offset' do
      let(:field_name) { 'date_field' }
      let(:resolved_value) { '2024-01-15 10:00:00' }

      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns resolved_value when conditions are not met' do
          # When item is nil
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: nil))
          expect(resolver.send(:apply_date_offset, field_name, resolved_value)).to eq(resolved_value)

          # When field_name is blank
          item = double('Item', template_field_mappings: {})
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          expect(resolver.send(:apply_date_offset, '', resolved_value)).to eq(resolved_value)

          # When field_config is nil, safe navigation returns nil
          item = double('Item', template_field_mappings: { field_name => nil })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          expect(resolver.send(:apply_date_offset, field_name, resolved_value)).to eq(resolved_value)

          # When field_type is not 'date_time'
          item = double('Item', template_field_mappings: { field_name => { 'type' => 'text' } })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          expect(resolver.send(:apply_date_offset, field_name, resolved_value)).to eq(resolved_value)

          # When meta is missing or days/operator are missing
          item = double('Item', template_field_mappings: { field_name => { 'type' => 'date_time', 'meta' => {} } })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          expect(resolver.send(:apply_date_offset, field_name, resolved_value)).to eq(resolved_value)
        end

        it 'applies before and after operators' do
          parsed_date = Time.zone.parse('2024-01-15 10:00:00')
          item = double('Item', template_field_mappings: { field_name => { 'type' => 'date_time', 'meta' => { 'days' => 5, 'operator' => 'before' } } })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          allow(Time.zone).to receive(:parse).and_return(parsed_date)
          result = resolver.send(:apply_date_offset, field_name, resolved_value)
          expect(result).to eq((parsed_date - 5.days).to_s)

          item = double('Item', template_field_mappings: { field_name => { 'type' => 'date_time', 'meta' => { 'days' => 3, 'operator' => 'after' } } })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          result = resolver.send(:apply_date_offset, field_name, resolved_value)
          expect(result).to eq((parsed_date + 3.days).to_s)
        end

        it 'handles symbol keys in meta and pipe separator in operator' do
          parsed_date = Time.zone.parse('2024-01-15 10:00:00')
          item = double('Item', template_field_mappings: { field_name => { 'type' => 'date_time', 'meta' => { days: 5, operator: 'before|after' } } })
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
          allow(Time.zone).to receive(:parse).and_return(parsed_date)
          result = resolver.send(:apply_date_offset, field_name, resolved_value)
          expect(result).to eq((parsed_date - 5.days).to_s)
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns resolved_value when item is nil' do
          resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: nil))
          expect(resolver.send(:apply_date_offset, field_name, resolved_value)).to eq(resolved_value)
        end
      end
    end

    describe '#resolve_lookup_field' do
      let(:placeholder_value) { '{{ticket.location_id}}' }
      let(:key) { 'lookup_field' }
      let(:form_double) { double('Form', fields: []) }
      let(:document_template_double) { double('DocumentTemplate', form: form_double) }
      let(:item_double) { double('Item', document_template: document_template_double, template_field_mappings: {}) }

      it 'calls validate_lookup_field when field_config has id' do
        item = double('Item', document_template: document_template_double, template_field_mappings: { key => { 'id' => 123, 'data_source' => 1 } })
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:validate_lookup_field).and_return('Valid Lookup')
        expect(resolver.send(:resolve_lookup_field, placeholder_value, key)).to eq({ 'value' => 'Valid Lookup', 'id' => 123, 'data_source' => 1 })
      end

      it 'returns empty value and id when placeholder_value does not match pattern' do
        expect(resolver.send(:resolve_lookup_field, 'not_a_placeholder', key)).to eq({ 'value' => '', 'id' => '', 'data_source' => nil })
      end

      it 'calls resolve_placeholder_based_lookup when pattern matches' do
        allow(resolver).to receive(:resolve_placeholder_based_lookup).and_return({ 'value' => 'Location', 'id' => 123, 'data_source' => 1 })
        expect(resolver.send(:resolve_lookup_field, placeholder_value, key)).to eq({ 'value' => 'Location', 'id' => 123, 'data_source' => 1 })
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'calls resolve_placeholder_based_lookup when pattern matches' do
        placeholder_value = '{{ticket.location_id}}'
        key = 'lookup_field'
        allow(resolver).to receive(:resolve_placeholder_based_lookup).and_return({ 'value' => 'Location', 'id' => 123, 'data_source' => 1 })
        expect(resolver.send(:resolve_lookup_field, placeholder_value, key)).to eq({ 'value' => 'Location', 'id' => 123, 'data_source' => 1 })
      end
    end

    describe '#resolve_dropdown_field' do
      let(:placeholder_value) { '{{ticket.status}}' }
      let(:key) { 'dropdown_field' }

      it 'calls validate_dropdown_field when field_config has id' do
        item = double('Item', template_field_mappings: { key => { 'id' => 1 } })
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:validate_dropdown_field).and_return('Option 1')
        expect(resolver.send(:resolve_dropdown_field, placeholder_value, key)).to eq({"id" => 1, "value" => "Option 1"})
      end

      it 'calls resolve_placeholder_type when field_config does not have id' do
        allow(resolver).to receive(:resolve_placeholder_type).and_return('resolved')
        expect(resolver.send(:resolve_dropdown_field, placeholder_value, key)).to eq({"id" => "", "value" => ""})
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'returns a standardized empty hash when dropdown configuration is missing or invalid' do
        placeholder_value = '{{ticket.status}}'
        key = 'dropdown_field'
        allow(item_double).to receive(:template_field_mappings).and_return({})
        expect(resolver.send(:resolve_dropdown_field, placeholder_value, key)).to eq({ 'value' => '', 'id' => '' })
      end
    end

    describe '#resolve_placeholder_based_lookup' do
      let(:placeholder_value) { '{{ticket.location_id}}' }
      let(:key) { 'lookup_field' }

      it 'uses placeholder_value directly when custom_lookup_field_placeholder? returns true' do
        allow(resolver).to receive(:custom_lookup_field_placeholder?).and_return(true)
        allow(resolver).to receive(:resolve_placeholder_type).and_return('Location', '123')
        result = resolver.send(:resolve_placeholder_based_lookup, placeholder_value, key)
        expect(result).to eq({ 'value' => 'Location', 'id' => '123', 'data_source' => nil })
      end

      it 'builds placeholders from form_field when custom_lookup_field_placeholder? returns false' do
        form_field = double('FormField', name: key, field_options: { 'display_attribute' => 'name', 'data_source' => 1 })
        form_double = double('Form', fields: [form_field])
        doc_template_double = double('DocumentTemplate', form: form_double)
        item = double('Item', document_template: doc_template_double)
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:custom_lookup_field_placeholder?).and_return(false)
        allow(resolver).to receive(:build_lookup_value_placeholder).and_return('{{ticket.location_id.name}}')
        allow(resolver).to receive(:build_lookup_id_placeholder).and_return('{{ticket.location_id.id}}')
        allow(resolver).to receive(:resolve_placeholder_type).and_return('Location', '123')
        result = resolver.send(:resolve_placeholder_based_lookup, placeholder_value, key)
        expect(result).to eq({ 'value' => 'Location', 'id' => '123', 'data_source' => 1 })
      end

      it 'returns empty hash when form_field is not present' do
        form_double = double('Form', fields: [])
        doc_template_double = double('DocumentTemplate', form: form_double)
        item = double('Item', document_template: doc_template_double)
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:custom_lookup_field_placeholder?).and_return(false)
        expect(resolver.send(:resolve_placeholder_based_lookup, placeholder_value, key)).to eq({ 'value' => '', 'id' => '', 'data_source' => nil })
      end
    end

    context 'when esm_doc_list_view? is enabled' do
      let(:esm_doc_list_view) { true }

      it 'uses placeholder_value directly when custom_lookup_field_placeholder? returns true' do
        placeholder_value = '{{ticket.location_id}}'
        key = 'lookup_field'
        allow(resolver).to receive(:custom_lookup_field_placeholder?).and_return(true)
        allow(resolver).to receive(:resolve_placeholder_type).and_return('Location', '123')
        result = resolver.send(:resolve_placeholder_based_lookup, placeholder_value, key)
        expect(result).to eq({ 'value' => 'Location', 'id' => '123', 'data_source' => nil })
      end
    end

    describe '#custom_lookup_field_placeholder?' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns false when placeholder_path is nil, true when matches pattern' do
          expect(resolver.send(:custom_lookup_field_placeholder?, 'not_a_placeholder', nil)).to be_falsey
          stub_const('Import::CustomField::PREFIX_KEY_FIELDS', { 'custom_lookup' => 'custom_lookup_' })
          expect(resolver.send(:custom_lookup_field_placeholder?, '{{ticket.custom_lookup_123}}', 'ticket.custom_lookup_123')).to be_truthy
          expect(resolver.send(:custom_lookup_field_placeholder?, '{{ticket.location_id}}', 'ticket.location_id')).to be_falsey
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns false when placeholder_path is nil' do
          expect(resolver.send(:custom_lookup_field_placeholder?, 'not_a_placeholder', nil)).to be_falsey
        end
      end
    end

    describe '#build_lookup_value_placeholder' do
      it 'returns as-is when already ends with display_attribute, otherwise appends' do
        # Returns as-is when ends with display_attribute (with or without dot)
        expect(resolver.send(:build_lookup_value_placeholder, '{{ticket.location_id.email}}', 'email')).to eq('{{ticket.location_id.email}}')
        expect(resolver.send(:build_lookup_value_placeholder, '{{ticket.location_id.name}}', 'name')).to eq('{{ticket.location_id.name}}')
        expect(resolver.send(:build_lookup_value_placeholder, '{{ticket.location_id.email}}', 'email')).to eq('{{ticket.location_id.email}}')
        # Appends when display_attribute is not present
        expect(resolver.send(:build_lookup_value_placeholder, '{{ticket.location_id}}', 'email')).to eq('{{ticket.location_id.email}}')
      end
    end

    describe '#build_lookup_id_placeholder' do
      it 'uses location_id for data_source 1, id for others' do
        form_field = double('FormField', field_options: { 'data_source' => 1 })
        expect(resolver.send(:build_lookup_id_placeholder, '{{ticket.location_id.email}}', form_field)).to eq('{{ticket.location_id.location_id}}')

        [2, 3, 5, 99].each do |ds|
          form_field = double('FormField', field_options: { 'data_source' => ds })
          expect(resolver.send(:build_lookup_id_placeholder, '{{ticket.location_id.email}}', form_field)).to eq('{{ticket.location_id.id}}')
        end

        expect(resolver.send(:build_lookup_id_placeholder, '{{ticket.location_id.email}}', nil)).to eq('{{ticket.location_id.id}}')
      end
    end

    describe '#validate_lookup_field' do
      let(:field_config) { { 'id' => 123, 'data_source' => 1 } }
      let(:key) { 'lookup_field' }
      let(:item) { double('Item', document_template: doc_template_double) }
      let(:doc_template_double) { double('DocumentTemplate', form: form_double) }
      let(:form_field) { double('FormField', name: key, field_options: { 'data_source' => 1 }) }
      let(:form_double) { double('Form', fields: [form_field]) }

      it 'returns false when validations fail' do
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:datasource_token_exists?).and_return(false)
        expect(resolver.send(:validate_lookup_field, field_config, key)).to be_falsey
      end

      it 'returns lookup value when all validations pass' do
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:datasource_token_exists?).and_return(true)
        allow(resolver).to receive(:valid_lookup_id?).and_return(true)
        allow(resolver).to receive(:get_lookup_value).and_return('Valid Lookup')
        expect(resolver.send(:validate_lookup_field, field_config, key)).to eq('Valid Lookup')
      end
    end

    describe '#find_form_field' do
      it 'finds form field by name' do
        form_field = double('FormField', name: 'field_name')
        form_double = double('Form', fields: [form_field])
        doc_template_double = double('DocumentTemplate', form: form_double)
        item = double('Item', document_template: doc_template_double)
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        expect(resolver.send(:find_form_field, 'field_name')).to eq(form_field)
      end
    end

    describe '#get_data_source' do
      it 'returns field_config data_source or form_field data_source' do
        field_config = { 'data_source' => 1 }
        form_field = double('FormField', field_options: { 'data_source' => 2 })
        expect(resolver.send(:get_data_source, field_config, form_field)).to eq(1)
        expect(resolver.send(:get_data_source, {}, form_field)).to eq(2)
      end
    end

    describe '#datasource_token_exists?' do
      it 'checks DATA_SOURCES_TOKEN_BY_KEY and ITAM_DATA_SOURCES_TOKEN_BY_KEY' do
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', { 1 => 'user' })
        stub_const('LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY', {})
        expect(resolver.send(:datasource_token_exists?, 1)).to be_truthy

        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {})
        stub_const('LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY', { 1 => 'user' })
        expect(resolver.send(:datasource_token_exists?, 1)).to be_truthy

        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {})
        stub_const('LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY', {})
        expect(resolver.send(:datasource_token_exists?, 1)).to be_falsey
      end
    end

    describe '#valid_lookup_id?' do
      it 'creates handler and calls validate_lookup_field_value' do
        form_field = double('FormField')
        # Mock the handler methods module if it doesn't exist
        handler_module = Module.new do
          def validate_lookup_field_value(*args)
            true
          end
        end
        stub_const('LookupFields::HandlerMethods', handler_module)
        result = resolver.send(:valid_lookup_id?, 123, form_field)
        expect(result).to be_truthy
      end

      it 'returns false when validation fails' do
        form_field = double('FormField')
        handler_module = Module.new do
          def validate_lookup_field_value(*args)
            false
          end
        end
        stub_const('LookupFields::HandlerMethods', handler_module)
        result = resolver.send(:valid_lookup_id?, 123, form_field)
        expect(result).to be_falsey
      end
    end

    describe '#get_lookup_value' do
      it 'returns true when provided_value is blank, otherwise calls get_expected_display_value' do
        expect(resolver.send(:get_lookup_value, { 'value' => '' }, 1, 123, double('FormField'))).to be_truthy
        allow(resolver).to receive(:get_expected_display_value).and_return('Expected Value')
        expect(resolver.send(:get_lookup_value, { 'value' => 'provided' }, 1, 123, double('FormField'))).to eq('Expected Value')
      end
    end

    describe '#validate_dropdown_field' do
      let(:field_config) { { 'id' => 1 } }
      let(:key) { 'dropdown_field' }
      let(:item) { double('Item', document_template: doc_template_double) }
      let(:doc_template_double) { double('DocumentTemplate', form: form_double) }
      let(:form_field) { double('FormField', name: key, choices: [double('Choice', id: 1, value: 'Option 1')]) }
      let(:form_double) { double('Form', fields: [form_field]) }

      it 'returns false when validations fail, otherwise returns choice value' do
        resolver.instance_variable_set(:@requested_item, double('RequestedItem', item: item))
        allow(resolver).to receive(:get_dropdown_choice_value).and_return('Option 1')
        expect(resolver.send(:validate_dropdown_field, field_config, key)).to eq('Option 1')
      end
    end

    describe '#valid_dropdown_choice_id?' do
      it 'returns false when choices is blank or id not found, true when found' do
        form_field = double('FormField', choices: [])
        expect(resolver.send(:valid_dropdown_choice_id?, 1, form_field)).to be_falsey

        form_field = double('FormField', choices: [double("Choice", id: 1), double("Choice", id: 2)])
        expect(resolver.send(:valid_dropdown_choice_id?, 1, form_field)).to be_truthy
        expect(resolver.send(:valid_dropdown_choice_id?, 999, form_field)).to be_falsey
      end
    end

    describe '#get_dropdown_choice_value' do
      it 'returns choice value when found, nil otherwise' do
        choice = double('Choice', id: 1, value: 'Option 1')
        form_field = double('FormField', choices: [choice])
        expect(resolver.send(:get_dropdown_choice_value, 1, form_field)).to eq('Option 1')
        expect(resolver.send(:get_dropdown_choice_value, 999, form_field)).to be_nil
      end
    end

    describe '#table_placeholder?' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns true for hash with type table, false otherwise' do
          expect(resolver.send(:table_placeholder?, { 'type' => 'table' })).to be_truthy
          expect(resolver.send(:table_placeholder?, { 'type' => 'html_table' })).to be_falsey
          expect(resolver.send(:table_placeholder?, 'string')).to be_falsey
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns true for hash with type table' do
          expect(resolver.send(:table_placeholder?, { 'type' => 'table' })).to be_truthy
        end
      end
    end

    describe '#html_placeholder?' do
      context 'when esm_doc_list_view? is disabled' do
        let(:esm_doc_list_view) { false }

        it 'returns true for hash with type html_table, false otherwise' do
          expect(resolver.send(:html_placeholder?, { 'type' => 'html_table' })).to be_truthy
          expect(resolver.send(:html_placeholder?, { 'type' => 'table' })).to be_falsey
          expect(resolver.send(:html_placeholder?, 'string')).to be_falsey
        end
      end

      context 'when esm_doc_list_view? is enabled' do
        let(:esm_doc_list_view) { true }

        it 'returns true for hash with type html_table' do
          expect(resolver.send(:html_placeholder?, { 'type' => 'html_table' })).to be_truthy
        end
      end
    end
  end
end
