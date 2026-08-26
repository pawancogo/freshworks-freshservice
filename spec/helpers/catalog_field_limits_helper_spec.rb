# frozen_string_literal: true

require 'spec_helper'

describe CatalogFieldLimitsHelper, type: :helper do
  include CatalogFieldLimitsHelper

  let(:mock_account) { double('account') }

  before do
    allow(Account).to receive(:current).and_return(mock_account)
    allow(mock_account).to receive(:catalog_extra_fields?).and_return(false)
  end

  describe '#calculate_catalog_item_field_limits' do
    context 'with no custom fields' do
      it 'returns limits for all supported field types' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(nil)

        expect(result).to be_a(Hash)
        expect(result['custom_text']).to eq(50)
        expect(result['custom_dropdown']).to eq(50)
        expect(result['custom_checkbox']).to eq(25)
        expect(result['custom_paragraph']).to eq(10)
        expect(result['custom_date']).to eq(10)
        expect(result['custom_number']).to eq(10)
        expect(result['custom_decimal']).to eq(10)
        expect(result['custom_lookup_bigint']).to eq(10)
        expect(result['custom_url']).to eq(50)
        expect(result['custom_dependent']).to eq(50)
        expect(result['custom_static_rich_text']).to eq(50)
        expect(result['custom_multi_select_dropdown']).to eq(20)
        expect(result['custom_formula']).to eq(5)
      end

      it 'excludes custom_big_number from output' do
        result = calculate_catalog_item_field_limits(nil)
        expect(result).not_to have_key('custom_big_number')
      end
    end

    context 'with existing custom fields' do
      let(:text_field) do
        double('field',
          id: '1',
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:dropdown_field) do
        double('field',
          id: '2',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [text_field, dropdown_field]
        )
      end

      it 'calculates remaining limits correctly' do
        result = calculate_catalog_item_field_limits(mock_item)

        # Both text and dropdown use varchar_255, so 50 - 2 = 48 remaining for each
        expect(result['custom_text']).to eq(48)
        expect(result['custom_dropdown']).to eq(48)
      end
    end

    context 'with nested dependent fields' do
      let(:parent_field) do
        double('parent_field',
          id: '1',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:child_field) do
        double('child_field',
          id: '2',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [parent_field, child_field]
        )
      end

      it 'counts nested fields correctly' do
        result = calculate_catalog_item_field_limits(mock_item)

        # Both parent and child use varchar_255, so 50 - 2 = 48 remaining
        expect(result['custom_dropdown']).to eq(48)
      end
    end

    context 'with duplicate fields in structure' do
      let(:duplicate_field) do
        double('field',
          id: '1', # Same ID
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [duplicate_field]
        )
      end

      it 'deduplicates fields by ID' do
        result = calculate_catalog_item_field_limits(mock_item)

        # Should count once: 50 - 1 = 49
        expect(result['custom_text']).to eq(49)
      end
    end

    context 'with catalog_extra_fields enabled' do
      before do
        allow(mock_account).to receive(:catalog_extra_fields?).and_return(true)
      end

      it 'includes additional column limits' do
        result = calculate_catalog_item_field_limits(nil)

        # varchar_255: 50 (base) + 70 (additional) = 120
        expect(result['custom_text']).to eq(120)
        expect(result['custom_dropdown']).to eq(120)

        # tiny_int_1: 25 (base) + 35 (additional) = 60
        expect(result['custom_checkbox']).to eq(60)
      end
    end

    context 'with custom_static_rich_text fields' do
      let(:rich_text_field) do
        double('field',
          id: '1',
          field_type: 'custom_static_rich_text',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [rich_text_field]
        )
      end

      it 'handles rich text fields with separate limit' do
        # Mock the constant
        stub_const('Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT', 50)

        result = calculate_catalog_item_field_limits(mock_item)

        # 50 - 1 = 49 remaining
        expect(result['custom_static_rich_text']).to eq(49)
      end
    end

    context 'with formula fields' do
      let(:formula_text_field) do
        double('field',
          id: '1',
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: true,
          field_options: { formula: 'true' }
        )
      end

      let(:formula_decimal_field) do
        double('field',
          id: '2',
          field_type: 'custom_decimal',
          deleted?: false,
          formula_field?: true,
          field_options: { formula: 'true' }
        )
      end

      let(:regular_text_field) do
        double('field',
          id: '3',
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: false,
          field_options: {}
        )
      end

      let(:mock_item_with_formulas) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [formula_text_field, formula_decimal_field, regular_text_field]
        )
      end

      it 'includes custom_formula limit in results' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(mock_item_with_formulas)

        # Should have custom_formula key
        expect(result).to have_key('custom_formula')
      end

      it 'calculates formula field limit correctly' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(mock_item_with_formulas)

        # 5 (total limit) - 2 (formula fields) = 3 remaining
        expect(result['custom_formula']).to eq(3)
      end

      it 'counts formula fields across different types' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(mock_item_with_formulas)

        # Only formula fields counted (not regular fields)
        expect(result['custom_formula']).to eq(3)
      end

      it 'does not count regular fields as formula fields' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        # Only regular field
        mock_item = double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [regular_text_field]
        )

        result = calculate_catalog_item_field_limits(mock_item)

        # No formula fields used: 5 - 0 = 5 remaining
        expect(result['custom_formula']).to eq(5)
      end

      it 'returns full limit when no formula fields exist' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(nil)

        expect(result['custom_formula']).to eq(5)
      end

      it 'formula fields still consume their underlying field type limit' do
        stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 5)

        result = calculate_catalog_item_field_limits(mock_item_with_formulas)

        # Formula text field + regular text field both use varchar_255
        # 50 - 2 = 48 remaining for custom_text
        expect(result['custom_text']).to eq(48)

        # Formula decimal field uses decimal column
        # 10 - 1 = 9 remaining for custom_decimal
        expect(result['custom_decimal']).to eq(9)

        # Formula limit: 5 - 2 = 3 remaining
        expect(result['custom_formula']).to eq(3)
      end
    end

    context 'with various field types' do
      let(:lookup_field) do
        double('field',
          id: '1',
          field_type: 'custom_lookup_bigint',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:multi_select_field) do
        double('field',
          id: '2',
          field_type: 'custom_multi_select_dropdown',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [lookup_field, multi_select_field]
        )
      end

      it 'handles different field types correctly' do
        result = calculate_catalog_item_field_limits(mock_item)

        # lookup uses lf_bigint: 10 - 1 = 9
        expect(result['custom_lookup_bigint']).to eq(9)

        # multi_select uses msf_ri: 20 - 1 = 19
        expect(result['custom_multi_select_dropdown']).to eq(19)
      end
    end
  end

  describe '#get_catalog_field_db_column_type' do
    it 'returns correct overrides for catalog-specific field types' do
      expect(get_catalog_field_db_column_type(:custom_url)).to eq('varchar_255'.to_sym)
      expect(get_catalog_field_db_column_type(:custom_date)).to eq('date_time'.to_sym)
      expect(get_catalog_field_db_column_type(:nested_field)).to eq('varchar_255'.to_sym)
      expect(get_catalog_field_db_column_type(:custom_dependent)).to eq('varchar_255'.to_sym)
      expect(get_catalog_field_db_column_type(:custom_lookup_bigint)).to eq(:lf_bigint)
      expect(get_catalog_field_db_column_type(:custom_multi_select_dropdown)).to eq(:msf_ri)
      expect(get_catalog_field_db_column_type(:custom_multi_lookup)).to eq(:msf_ri)
    end

    it 'falls back to CUSTOM_FIELD_PROPS for standard field types' do
      # Mock the constant
      allow(CustomFields::Constants::CUSTOM_FIELD_PROPS).to receive(:[])
        .with(:custom_text)
        .and_return({ db_column_type: 'varchar_255'.to_sym })

      expect(get_catalog_field_db_column_type(:custom_text)).to eq('varchar_255'.to_sym)
    end

    it 'returns nil for unknown field types' do
      expect(get_catalog_field_db_column_type(:unknown_field_type)).to be_nil
    end
  end

  describe 'private methods' do
    describe '#build_column_limits_map' do
      it 'builds basic column limits map' do
        result = send(:build_column_limits_map)

        expect(result).to be_a(Hash)
        expect(result['varchar_255'.to_sym]).to eq(50)
        expect(result['integer_11'.to_sym]).to eq(10)
        expect(result['date_time'.to_sym]).to eq(10)
        expect(result['tiny_int_1'.to_sym]).to eq(25)
        expect(result['text'.to_sym]).to eq(10)
      end

      context 'with extra fields enabled' do
        before do
          allow(mock_account).to receive(:catalog_extra_fields?).and_return(true)
        end

        it 'includes additional limits' do
          result = send(:build_column_limits_map)

          expect(result['varchar_255'.to_sym]).to eq(120) # 50 + 70
          expect(result['tiny_int_1'.to_sym]).to eq(60)   # 25 + 35
        end
      end
    end

    describe 'field processing behavior' do
      let(:parent_field) do
        double('parent',
          id: '1',
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:child_field) do
        double('child',
          id: '2',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )
      end

      let(:mock_item) do
        double('item',
          respond_to?: ->(method) { method == :flat_fields },
          flat_fields: [parent_field, child_field]
        )
      end

      it 'processes all fields from flat_fields' do
        result = calculate_catalog_item_field_limits(mock_item)

        # Both fields use varchar_255, so usage count is 2 for that column type
        expect(result['custom_text']).to eq(48)  # 50 - 2 (both text and dropdown use varchar_255)
        expect(result['custom_dropdown']).to eq(48)  # 50 - 2 (both text and dropdown use varchar_255)
      end

      it 'handles deleted fields correctly' do
        allow(parent_field).to receive(:deleted?).and_return(true)

        result = calculate_catalog_item_field_limits(mock_item)

        # Only child_field (dropdown) is counted, parent_field (text) is deleted
        expect(result['custom_text']).to eq(49)  # 50 - 1 (only dropdown field counted for varchar_255)
        expect(result['custom_dropdown']).to eq(49)  # 50 - 1 (only dropdown field counted for varchar_255)
      end
    end

    describe '#calculate_regular_field_limit' do
      let(:column_limits_map) { { 'varchar_255'.to_sym => 50, 'tiny_int_1'.to_sym => 25 } }
      let(:column_usage_map) { { 'varchar_255'.to_sym => 2, 'tiny_int_1'.to_sym => 1 } }

      context 'when db_column_type is nil' do
        it 'returns 0 for unsupported field types' do
          # Mock get_catalog_field_db_column_type to return nil
          allow(self).to receive(:get_catalog_field_db_column_type).with(:unsupported_field).and_return(nil)

          result = send(:calculate_regular_field_limit, :unsupported_field, column_limits_map, column_usage_map)
          expect(result).to eq(0)
        end
      end

      context 'when max_limit is nil' do
        it 'returns 0 when column type has no defined limit' do
          # Mock get_catalog_field_db_column_type to return a column type not in the limits map
          allow(self).to receive(:get_catalog_field_db_column_type).with(:unknown_column_type).and_return(:unknown_column)

          result = send(:calculate_regular_field_limit, :unknown_column_type, column_limits_map, column_usage_map)
          expect(result).to eq(0)
        end
      end

      context 'when both db_column_type and max_limit exist' do
        it 'calculates remaining limit correctly' do
          allow(self).to receive(:get_catalog_field_db_column_type).with(:custom_text).and_return('varchar_255'.to_sym)

          result = send(:calculate_regular_field_limit, :custom_text, column_limits_map, column_usage_map)
          expect(result).to eq(48) # 50 - 2
        end
      end
    end
  end
end
