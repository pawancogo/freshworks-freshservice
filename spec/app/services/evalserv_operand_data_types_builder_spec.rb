# frozen_string_literal: true

require 'spec_helper'

RSpec.describe EvalservOperandDataTypesBuilder, type: :service do
  include Catalog::ItemHelper

  let(:account) { Account.current }
  let(:category) { create_service_category }

  describe '.call' do
    it 'maps current_field from field_details.type' do
      result = described_class.call(
        expr: '{{current_field}} > 1',
        options: { field_details: { name: 'current_field', type: 'custom_number', options: {} } }
      )
      expect(result).to eq('current_field' => 'number')
    end

    it 'maps current_field custom_date to date' do
      result = described_class.call(
        expr: '{{current_field}}',
        options: { field_details: { name: 'current_field', type: 'custom_date', options: {} } }
      )
      expect(result).to eq('current_field' => 'date')
    end

    it 'maps current_field custom_date_time to date_time when date_only is absent (same as date_only false)' do
      result = described_class.call(
        expr: '{{current_field}}',
        options: { field_details: { name: 'current_field', type: 'custom_date_time', options: {} } }
      )
      expect(result).to eq('current_field' => 'date_time')
    end

    it 'maps current_field custom_date_time to date_time when field_details.options date_only is false' do
      result = described_class.call(
        expr: '{{current_field}}',
        options: {
          field_details: {
            name: 'current_field',
            type: 'custom_date_time',
            options: { 'date_only' => false }
          }
        }
      )
      expect(result).to eq('current_field' => 'date_time')
    end

    it 'maps current_field custom_date_time to date when field_details.options date_only is true (date-only field)' do
      result = described_class.call(
        expr: '{{current_field}}',
        options: {
          field_details: {
            name: 'current_field',
            type: 'custom_date_time',
            options: { 'date_only' => true }
          }
        }
      )
      expect(result).to eq('current_field' => 'date')
    end

    it 'omits current_field when field_details.type has no CATALOG_FIELD_TYPE_TO_EVALSERV mapping' do
      result = described_class.call(
        expr: '{{current_field}} + {{cost}}',
        options: {
          module_name: 'service_catalog',
          field_details: { name: 'current_field', type: 'custom_not_in_evalserv_map', options: {} }
        }
      )
      expect(result).to eq('cost' => 'decimal')
    end

    it 'maps default catalog placeholders without module_id' do
      result = described_class.call(
        expr: '{{cost}} + {{name}} + {{estimated_delivery}}',
        options: { module_name: 'service_catalog' }
      )
      expect(result).to eq(
        'cost' => 'decimal',
        'name' => 'text',
        'estimated_delivery' => 'number'
      )
    end

    context 'with a catalog item' do
      let(:item) { create_service_item_with_custom_number_field(category.id).tap(&:reload) }
      let(:number_placeholder) do
        big_number_type = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number]
        fld = item.flat_fields.find { |f| f.type == big_number_type }
        fld.name.chomp("_#{account.id}")
      end

      it 'maps custom fields from the catalog item' do
        expr = "{{#{number_placeholder}}} + {{cost}}"
        result = described_class.call(
          expr: expr,
          options: { module_name: 'service_catalog', module_id: item.id }
        )
        expect(result[number_placeholder]).to eq('number')
        expect(result['cost']).to eq('decimal')
      end
    end

    context 'with date-only custom field on item' do
      let(:item) { create_service_item_with_custom_date_only_field(category.id).tap(&:reload) }
      let(:date_field) { item.flat_fields.first }
      let(:date_ph) { date_field.name.chomp("_#{account.id}") }

      it 'uses date_only from field options' do
        result = described_class.call(
          expr: "{{#{date_ph}}}",
          options: { module_name: 'service_catalog', module_id: item.id }
        )
        expect(result[date_ph]).to eq('date')
      end
    end

    context 'when a catalog field has no CATALOG_FIELD_TYPE_TO_EVALSERV mapping' do
      let(:item) { create_service_item(category.id).tap(&:reload) }
      let(:placeholder_base) { 'cf_unmapped_eval_type' }
      let(:unmapped_field) do
        instance_double(
          Catalog::ItemFormField,
          deleted: false,
          archived?: false,
          name: "#{placeholder_base}_#{account.id}",
          field_type: 'custom_not_in_evalserv_map',
          field_options: {}
        )
      end

      before do
        allow(Account.current.catalog_items).to receive(:find_by).with(id: item.id).and_return(item)
        allow(item).to receive(:flat_fields).and_return([unmapped_field])
      end

      it 'excludes that operand from the types hash' do
        result = described_class.call(
          expr: "{{#{placeholder_base}}}",
          options: { module_name: 'service_catalog', module_id: item.id }
        )
        expect(result).to eq({})
      end
    end
  end

  describe 'isolated branch / line coverage' do
    describe '.call factory delegation' do
      it 'delegates to a new instance and returns its #call result' do
        builder = instance_double(described_class, call: { 'name' => 'text' })
        expect(described_class).to receive(:new).with(expr: '{{name}}', options: { foo: 1 }).and_return(builder)
        expect(described_class.call(expr: '{{name}}', options: { foo: 1 })).to eq('name' => 'text')
      end
    end

    describe '#initialize coercions' do
      it 'coerces nil expr to an empty string' do
        builder = described_class.new(expr: nil, options: nil)
        expect(builder.instance_variable_get(:@expr)).to eq('')
      end

      it 'wraps options in HashWithIndifferentAccess' do
        builder = described_class.new(expr: '', options: { 'module_name' => 'service_catalog' })
        opts = builder.instance_variable_get(:@options)
        expect(opts).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(opts[:module_name]).to eq('service_catalog')
      end

      it 'tolerates a nil options arg' do
        builder = described_class.new(expr: '', options: nil)
        expect(builder.instance_variable_get(:@options)).to eq({})
      end
    end

    describe '#call result composition' do
      it 'returns an empty hash for an expression with no placeholders' do
        result = described_class.new(expr: 'no placeholders here', options: {}).call
        expect(result).to eq({})
      end

      it 'drops operands whose resolve_type returns nil' do
        result = described_class.new(
          expr: '{{name}} + {{unknown_thing}}',
          options: { module_name: 'service_catalog' }
        ).call
        expect(result).to eq('name' => 'text')
      end

      it 'uniquifies repeated operand names from #operand_names' do
        builder = described_class.new(
          expr: '{{name}} + {{name}} + {{ name }}',
          options: { module_name: 'service_catalog' }
        )
        expect(builder.send(:operand_names)).to eq(['name'])
      end
    end

    describe '#resolve_type private method' do
      let(:builder) { described_class.new(expr: '', options: { module_name: 'service_catalog' }) }

      it 'returns nil for a blank name' do
        expect(builder.send(:resolve_type, '')).to be_nil
        expect(builder.send(:resolve_type, '   ')).to be_nil
      end

      it 'delegates to type_for_current_field for the current_field placeholder' do
        b = described_class.new(
          expr: "{{#{described_class::CURRENT_FIELD}}}",
          options: { field_details: { type: 'custom_text', options: {} } }
        )
        expect(b.send(:resolve_type, described_class::CURRENT_FIELD)).to eq('text')
      end

      it 'returns the eval type for a known default catalog placeholder' do
        expect(builder.send(:resolve_type, 'cost')).to eq('decimal')
        expect(builder.send(:resolve_type, 'estimated_delivery')).to eq('number')
      end

      it 'returns nil for a non-default placeholder when not in service_catalog mode' do
        b = described_class.new(expr: '', options: { module_name: 'ticket', module_id: 99 })
        expect(b.send(:resolve_type, 'cf_anything')).to be_nil
      end

      it 'returns nil for a non-default placeholder when module_id is missing' do
        b = described_class.new(expr: '', options: { module_name: 'service_catalog' })
        expect(b.send(:resolve_type, 'cf_anything')).to be_nil
      end
    end

    describe '#service_catalog? and #module_id' do
      it 'returns true only when module_name is "service_catalog"' do
        sc = described_class.new(expr: '', options: { module_name: 'service_catalog' })
        non_sc = described_class.new(expr: '', options: { module_name: 'ticket' })
        absent = described_class.new(expr: '', options: {})
        expect(sc.send(:service_catalog?)).to be true
        expect(non_sc.send(:service_catalog?)).to be false
        expect(absent.send(:service_catalog?)).to be false
      end

      it 'reads module_id from options' do
        b = described_class.new(expr: '', options: { module_id: 42 })
        expect(b.send(:module_id)).to eq(42)
      end
    end

    describe '#field_type_from_catalog' do
      let(:builder) do
        described_class.new(expr: '', options: { module_name: 'service_catalog', module_id: 7 })
      end

      it 'returns nil when no field maps to the placeholder' do
        allow(builder).to receive(:fields_by_placeholder_name).and_return({})
        expect(builder.send(:field_type_from_catalog, 'cf_missing')).to be_nil
      end

      it 'returns the evalserv type for the resolved field' do
        field = double('field', field_type: 'custom_number', field_options: nil)
        allow(builder).to receive(:fields_by_placeholder_name).and_return('cf_qty' => field)
        expect(builder.send(:field_type_from_catalog, 'cf_qty')).to eq('number')
      end
    end

    describe '#fields_by_placeholder_name memoization' do
      it 'memoizes the result of build_fields_index' do
        builder = described_class.new(expr: '', options: { module_name: 'service_catalog', module_id: 9 })
        expect(builder).to receive(:build_fields_index).once.and_return({ 'cf_a' => :field })
        2.times { builder.send(:fields_by_placeholder_name) }
      end
    end

    describe '#build_fields_index' do
      let(:builder) do
        described_class.new(expr: '', options: { module_name: 'service_catalog', module_id: 11 })
      end
      let(:catalog_items_relation) { double('catalog_items_relation') }
      let(:item) { double('item') }

      before do
        allow(Account).to receive(:current).and_return(double('account', catalog_items: catalog_items_relation))
      end

      it 'returns an empty hash when the catalog item is not found' do
        allow(catalog_items_relation).to receive(:find_by).with(id: 11).and_return(nil)
        expect(builder.send(:build_fields_index)).to eq({})
      end

      it 'skips deleted, archived, and blank-named fields and indexes the rest by placeholder base name' do
        kept = double('kept_field', deleted: false, archived?: false, name: 'cf_kept_99')
        deleted = double('deleted', deleted: true, archived?: false, name: 'cf_deleted_1')
        archived = double('archived', deleted: false, archived?: true, name: 'cf_archived_2')
        blank = double('blank', deleted: false, archived?: false, name: '')
        allow(catalog_items_relation).to receive(:find_by).with(id: 11).and_return(item)
        allow(item).to receive(:flat_fields).and_return([kept, deleted, archived, blank])

        idx = builder.send(:build_fields_index)
        expect(idx.keys).to eq(['cf_kept'])
        expect(idx['cf_kept']).to eq(kept)
      end
    end

    describe '#normalize_placeholder_base_name' do
      let(:builder) { described_class.new(expr: '', options: {}) }

      it 'returns nil for nil and empty input' do
        expect(builder.send(:normalize_placeholder_base_name, nil)).to be_nil
        expect(builder.send(:normalize_placeholder_base_name, '')).to be_nil
      end

      it 'strips a trailing _<digits> suffix' do
        expect(builder.send(:normalize_placeholder_base_name, 'cf_quantity_42')).to eq('cf_quantity')
      end

      it 'returns the name unchanged when there is no numeric suffix' do
        expect(builder.send(:normalize_placeholder_base_name, 'cf_quantity')).to eq('cf_quantity')
      end
    end

    describe '#catalog_field_to_evalserv_type' do
      let(:builder) { described_class.new(expr: '', options: {}) }

      it 'maps non-date custom types via CATALOG_FIELD_TYPE_TO_EVALSERV' do
        field = double('field', field_type: 'custom_decimal', field_options: nil)
        expect(builder.send(:catalog_field_to_evalserv_type, field)).to eq('decimal')
      end

      it 'returns nil for a custom type with no mapping' do
        field = double('field', field_type: 'custom_unknown', field_options: nil)
        expect(builder.send(:catalog_field_to_evalserv_type, field)).to be_nil
      end

      it 'delegates to FormService::Formula::Utils.resolve_date_output_type for date_time' do
        field = double('field', field_type: 'custom_date_time', field_options: { 'date_only' => true })
        expect(FormService::Formula::Utils).to receive(:resolve_date_output_type)
          .with({ 'date_only' => true }).and_return('date')
        expect(builder.send(:catalog_field_to_evalserv_type, field)).to eq('date')
      end

      it 'passes an empty hash to resolve_date_output_type when field_options is nil' do
        field = double('field', field_type: 'custom_date', field_options: nil)
        expect(FormService::Formula::Utils).to receive(:resolve_date_output_type).with({}).and_return('date_time')
        expect(builder.send(:catalog_field_to_evalserv_type, field)).to eq('date_time')
      end
    end

    describe '#type_for_current_field' do
      it 'returns nil when field_details is absent' do
        b = described_class.new(expr: '', options: {})
        expect(b.send(:type_for_current_field)).to be_nil
      end

      it 'returns nil when field_details is blank' do
        b = described_class.new(expr: '', options: { field_details: {} })
        expect(b.send(:type_for_current_field)).to be_nil
      end

      it 'returns nil when field_details has no :type key' do
        b = described_class.new(expr: '', options: { field_details: { options: {} } })
        expect(b.send(:type_for_current_field)).to be_nil
      end

      it 'reads :type via the with_indifferent_access wrapper (string keys ok)' do
        b = described_class.new(
          expr: '',
          options: { field_details: { 'type' => 'custom_text', 'options' => {} } }
        )
        expect(b.send(:type_for_current_field)).to eq('text')
      end
    end

    describe '#type_from_field_details' do
      let(:builder) { described_class.new(expr: '', options: {}) }

      it 'returns nil for a blank catalog_type' do
        expect(builder.send(:type_from_field_details, '', {})).to be_nil
        expect(builder.send(:type_from_field_details, nil, nil)).to be_nil
      end

      it 'maps "custom_date" to date directly (legacy alias)' do
        expect(builder.send(:type_from_field_details, 'custom_date', nil)).to eq('date')
      end

      it 'delegates "custom_date_time" to evalserv_date_type_from_declared_options' do
        expect(builder.send(:type_from_field_details, 'custom_date_time', { 'date_only' => true })).to eq('date')
        expect(builder.send(:type_from_field_details, 'custom_date_time', { 'date_only' => false })).to eq('date_time')
      end

      it 'falls through to map_declared_field_type for any other catalog_type' do
        expect(builder.send(:type_from_field_details, 'custom_decimal', nil)).to eq('decimal')
      end
    end

    describe '#evalserv_date_type_from_declared_options' do
      let(:builder) { described_class.new(expr: '', options: {}) }

      it 'treats true (boolean) as date-only' do
        expect(builder.send(:evalserv_date_type_from_declared_options, { date_only: true })).to eq('date')
      end

      it 'treats "true" (string) as date-only' do
        expect(builder.send(:evalserv_date_type_from_declared_options, { 'date_only' => 'true' })).to eq('date')
      end

      it 'treats false (boolean) as date_time' do
        expect(builder.send(:evalserv_date_type_from_declared_options, { date_only: false })).to eq('date_time')
      end

      it 'treats "false" (string) as date_time' do
        expect(builder.send(:evalserv_date_type_from_declared_options, { 'date_only' => 'false' })).to eq('date_time')
      end

      it 'defaults to date_time when date_only is absent or options is nil' do
        expect(builder.send(:evalserv_date_type_from_declared_options, nil)).to eq('date_time')
        expect(builder.send(:evalserv_date_type_from_declared_options, {})).to eq('date_time')
      end
    end

    describe '#map_declared_field_type' do
      let(:builder) { described_class.new(expr: '', options: {}) }

      it 'returns nil for a blank field_type' do
        expect(builder.send(:map_declared_field_type, nil)).to be_nil
        expect(builder.send(:map_declared_field_type, '')).to be_nil
      end

      it 'returns the input unchanged when it is already an EVALSERV_TYPE' do
        described_class::EVALSERV_TYPES.each do |t|
          expect(builder.send(:map_declared_field_type, t)).to eq(t)
        end
      end

      it 'looks up the catalog mapping for known custom_* types' do
        expect(builder.send(:map_declared_field_type, 'custom_checkbox')).to eq('boolean')
        expect(builder.send(:map_declared_field_type, 'custom_dropdown')).to eq('text')
      end

      it 'returns nil for an unknown declared field type' do
        expect(builder.send(:map_declared_field_type, 'custom_not_in_evalserv_map')).to be_nil
      end
    end
  end
end
