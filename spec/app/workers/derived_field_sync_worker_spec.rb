# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DerivedFieldSyncWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:catalog_item) { instance_double(Catalog::Item, id: 1) }
  let(:derived_field_id) { 'derived-field-uuid' }
  let(:formserv) { instance_double(CatalogItemFormserv) }

  before do
    allow(CatalogItemFormserv).to receive(:new).and_return(formserv)
    allow(formserv).to receive(:sync_item_field)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#sync_catalog_item' do
    context 'when derived field is not dependent' do
      let(:derived_field) do
        instance_double(Catalog::ItemFormField, id: derived_field_id, dependent?: false)
      end

      before do
        allow(catalog_item).to receive(:find_field_by).with(:id, derived_field_id).and_return(derived_field)
      end

      it 'skips ensure_nested_fields_have_columns and still syncs the field' do
        expect(worker).not_to receive(:ensure_nested_fields_have_columns)

        worker.send(:sync_catalog_item, catalog_item, derived_field_id)

        expect(formserv).to have_received(:sync_item_field).with(catalog_item, derived_field_id)
      end
    end

    context 'when derived field is not found (nil)' do
      before do
        allow(catalog_item).to receive(:find_field_by).with(:id, derived_field_id).and_return(nil)
      end

      it 'skips ensure_nested_fields_have_columns and still syncs the field' do
        expect(worker).not_to receive(:ensure_nested_fields_have_columns)

        worker.send(:sync_catalog_item, catalog_item, derived_field_id)

        expect(formserv).to have_received(:sync_item_field).with(catalog_item, derived_field_id)
      end
    end

    context 'when derived field is dependent but first_nested has no level-3 children' do
      let(:first_nested) do
        instance_double(Catalog::ItemFormField, column_name: 'string_ri_14', nested_fields: nil)
      end
      let(:derived_field) do
        instance_double(Catalog::ItemFormField,
                        id: derived_field_id, dependent?: true, nested_fields: [first_nested])
      end

      before do
        allow(catalog_item).to receive(:find_field_by).with(:id, derived_field_id).and_return(derived_field)
      end

      it 'rescues the error and logs it' do
        worker.send(:sync_catalog_item, catalog_item, derived_field_id)

        expect(Rails.logger).to have_received(:error).with(/Failed to sync field/)
      end
    end
  end

  describe '#ensure_nested_fields_have_columns' do
    context 'when derived field has no nested fields' do
      let(:derived_field) do
        instance_double(Catalog::ItemFormField, nested_fields: [])
      end

      it 'returns early without allocating any column' do
        expect(formserv).not_to receive(:sync_item_field)

        worker.send(:ensure_nested_fields_have_columns, derived_field, catalog_item)
      end
    end

    context 'when nested_fields returns nil' do
      let(:derived_field) do
        instance_double(Catalog::ItemFormField, nested_fields: nil)
      end

      it 'returns early without raising' do
        expect { worker.send(:ensure_nested_fields_have_columns, derived_field, catalog_item) }.not_to raise_error
      end
    end

    context 'when nested_fields.first returns nil (first_nested is nil)' do
      let(:derived_field) { instance_double(Catalog::ItemFormField) }

      before do
        allow(derived_field).to receive(:nested_fields)
          .and_return([instance_double(Catalog::ItemFormField)], [])
      end

      it 'returns early via the nil-safe column_name guard' do
        expect { worker.send(:ensure_nested_fields_have_columns, derived_field, catalog_item) }.not_to raise_error
      end
    end

    context 'when first nested field does not yet have a column_name' do
      let(:first_nested) do
        instance_double(Catalog::ItemFormField, column_name: nil)
      end
      let(:derived_field) do
        instance_double(Catalog::ItemFormField, nested_fields: [first_nested])
      end

      it 'returns early without looking for a second nested field' do
        expect(first_nested).not_to receive(:nested_fields)

        worker.send(:ensure_nested_fields_have_columns, derived_field, catalog_item)
      end
    end

    context 'when second nested field already has a column_name' do
      let(:second_nested) do
        instance_double(Catalog::ItemFormField, column_name: 'string_ri_15')
      end
      let(:first_nested) do
        instance_double(Catalog::ItemFormField, column_name: 'string_ri_14', nested_fields: [second_nested])
      end
      let(:derived_field) do
        instance_double(Catalog::ItemFormField, nested_fields: [first_nested])
      end

      it 'skips update_column_name because the column is already allocated' do
        expect(second_nested).not_to receive(:update_column_name)

        worker.send(:ensure_nested_fields_have_columns, derived_field, catalog_item)
      end
    end
  end
end
