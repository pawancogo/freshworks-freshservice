# frozen_string_literal: true
require 'spec_helper'

describe NullifyCustomFields::CatalogItem, type: :worker do
  include Catalog::ItemHelper
  let(:worker) { described_class.new }
  let(:category) { create_service_category }
  let(:catalog_item) { create_service_item(category.id) }

  describe '#get_query_str' do
    let(:col_array) { %w(richtext_ri_01) }
    context 'when dom_type is rich text' do
      let(:dom_type) { ::Catalog::ItemConstants::RICH_TEXT }

      it 'should add criave table condition for rich text fields' do
        result = worker.get_query_str(col_array, dom_type)
        expect(result).to include('criave.richtext_ri_01 IS NOT NULL')
        expect(result).not_to include('criv.')
        expect(result).not_to include('lfv.')
        expect(result).not_to include('msv.')
      end

      it 'should handle multiple columns for rich text fields' do
        col_array = %w(richtext_ri_01 richtext_ri_02)
        result = worker.get_query_str(col_array, dom_type)
        expect(result).to include('criave.richtext_ri_01 IS NOT NULL')
        expect(result).to include('criave.richtext_ri_02 IS NOT NULL')
        expect(result).to include(' or ')
      end
    end

    context 'when dom_type is text' do
      it 'should add criv table condition for text fields' do
        result = worker.get_query_str(%w(string_ri_51), 'text', true)
        expect(result).to include('criav.string_ri_51 IS NOT NULL')
      end
    end

    context 'when is_formula_field is true' do
      it 'should add JSON_EXTRACT condition for formula fields' do
        result = worker.get_query_str(%w(formula_str_ri_01), 'text', false, true)
        expect(result).to include("JSON_EXTRACT(criave.formulas, '$.formula_str_ri_01') IS NOT NULL")
      end

      it 'should handle multiple formula columns' do
        col_array = %w(formula_str_ri_01 formula_str_ri_02)
        result = worker.get_query_str(col_array, 'text', false, true)
        expect(result).to include("JSON_EXTRACT(criave.formulas, '$.formula_str_ri_01') IS NOT NULL")
        expect(result).to include("JSON_EXTRACT(criave.formulas, '$.formula_str_ri_02') IS NOT NULL")
        expect(result).to include(' or ')
      end
    end
  end

  describe '#perform_job' do
    let(:args) do
      {
        dom_type: dom_type,
        col_array: ['richtext_ri_01'],
        is_additional_table: false
      }
    end

    context 'when dom_type is rich text' do
      it 'should nullify rich text field value' do
        catalog_item_with_rte = create_service_item_with_rte_field(category.id)
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, catalog_item_with_rte.id, 1)
        rich_text_field = catalog_item_with_rte.flat_fields.first
        rich_text_value = '<p><strong>Rich text content</strong> to be nullified</p>'
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(worker).to receive(:update_downstream_services)
        requested_item.requested_item_value_attributes = { rich_text_field.name => rich_text_value }
        requested_item.save!
        expect(requested_item.requested_item_additional_value_ext).to be_present
        expect(requested_item.requested_item_additional_value_ext.send(rich_text_field.column_name)).to eq(rich_text_value)
        perform_args = {
          dom_type: rich_text_field.dom_type,
          col_array: [rich_text_field.column_name],
          is_additional_table: false
        }
        worker.perform_job(catalog_item_with_rte, perform_args)
        requested_item.reload
        expect(requested_item.requested_item_additional_value_ext.send(rich_text_field.column_name)).to be_nil
      end
    end

    context 'when attachment field is deleted' do
      it 'should migrate attachment field attachments to default attachments' do
        catalog_item_with_attachment = create_service_item_with_attachment_field(category.id)
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, catalog_item_with_attachment.id, 1)
        attachment_field = catalog_item_with_attachment.flat_fields.first
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        # Create field-specific attachments (parent_type = column_name)
        Account.current.attachments.create!(
          attachable_id: requested_item.id,
          attachable_type: 'Catalog::RequestedItem',
          parent_type: attachment_field.column_name,
          content_file_name: 'test_file.pdf',
          content_content_type: 'application/pdf',
          content_file_size: 1024
        )
        expect(requested_item.field_attachments.count).to eq(1)
        expect(requested_item.field_attachments.first.parent_type).to eq(attachment_field.column_name)
        # Mark field as deleted using update_field
        catalog_item_with_attachment.update_field(attachment_field.id, { deleted: true })
        catalog_item_with_attachment.save!
        catalog_item_with_attachment.reload
        expect(catalog_item_with_attachment.deleted_fields.count).to eq(1)
        # Call CatalogFormservDelete worker
        formserv_worker = NullifyCustomFields::CatalogFormservDelete.new
        allow(formserv_worker).to receive(:scoper).and_return(Account.current)
        formserv_worker.perform(item_id: catalog_item_with_attachment.id)
        # Verify attachments are migrated to default (parent_type = nil)
        requested_item.reload
        expect(requested_item.default_attachments.count).to eq(1)
        expect(requested_item.default_attachments.first.parent_type).to be_nil
        expect(requested_item.field_attachments.count).to eq(0)
      end
    end

    context 'when dom_type is checkbox' do
      it 'sets checkbox field value to false' do
        item = create_service_item(category.id)
        item.fields = [ get_field({ type: :custom_checkbox, label: 'cb field' }) ]
        item.save!
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.first
        requested_item.requested_item_value_attributes = { field.name => true }
        requested_item.save!
        expect(requested_item.requested_item_value.send(field.column_name)).to eq(true)
        perform_args = { dom_type: field.dom_type, col_array: [field.column_name], is_additional_table: false }
        worker.perform_job(item, perform_args)
        requested_item.reload
        expect(requested_item.requested_item_value.send(field.column_name)).to eq(false)
      end
    end

    context 'when dom_type is text' do
      it 'nullifies text field value' do
        item = create_service_item(category.id)
        item.fields = [ get_field({ type: :custom_text, label: 'txt field' }) ]
        item.save!
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.first
        requested_item.requested_item_value_attributes = { field.name => 'Some value' }
        requested_item.save!
        expect(requested_item.requested_item_value.send(field.column_name)).to eq('Some value')
        perform_args = { dom_type: field.dom_type, col_array: [field.column_name], is_additional_table: false }
        worker.perform_job(item, perform_args)
        requested_item.reload
        expect(requested_item.requested_item_value.send(field.column_name)).to be_nil
      end

      it 'nullifies text field value in additional table when is_additional_table is true' do
        allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
        item = create_service_item(category.id)
        item.fields = [ get_field({ type: :custom_text, generate_id: :true }) ]
        item.save!
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        req_item_value = requested_item.build_requested_item_value
        req_item_value.requested_item_id = requested_item.id
        req_item_value.save!
        additional_value = req_item_value.build_requested_item_additional_value
        additional_value.string_ri_51 = 'test value'
        additional_value.save!
        # Verify value is stored in additional values table
        expect(additional_value.string_ri_51).to eq('test value')
        perform_args = { dom_type: 'text', col_array: ['string_ri_51'], is_additional_table: true }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)
        additional_value.reload
        expect(additional_value.string_ri_51).to be_nil
      end
    end

    context 'when dom_type is multi_select_dropdown' do
      it 'removes key from msv.multi_dropdown_data' do
        item = create_service_item_with_multiselect_dropdown_field(category.id)
        field = item.flat_fields.first
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        multi_select_field_values = [field.choices.first.value, field.choices.second.value]
        requested_item.requested_item_value_attributes = { field.name => multi_select_field_values }
        requested_item.save
        msv = Catalog::RequestedItemMsValue.find_by(account_id: requested_item.account_id, requested_item_id: requested_item.id)
        expect(msv.multi_dropdown_data.keys.first).to eq(field.column_name)
        perform_args = { dom_type: field.dom_type, col_array: [field.column_name], is_additional_table: false }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)
        msv.reload
        expect(msv.multi_dropdown_data.keys.first).to be_nil
      end
    end

    context 'when dom_type is lookup field' do
      it 'nullifies lookup field value' do
        item = create_service_item_with_location_lookup_fields(category.id)
        field = item.flat_fields.first
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        location_id = Account.current.cmdb_locations.sample.id
        requested_item.requested_item_value_attributes = { field.name => location_id }
        requested_item.save!
        lfv = LookupFieldValue.find_by(account_id: requested_item.account_id, object_id: requested_item.id, module_id: LookupFields::Constants::LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog])
        expect(lfv.send(field.column_name)).to eq(location_id)
        perform_args = { dom_type: field.dom_type, col_array: [field.column_name], is_additional_table: false }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)
        lfv.reload
        expect(lfv.send(field.column_name)).to be_nil
      end
    end

    context 'when field is a formula field' do
      it 'removes formula value from formulas JSON column' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)

        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Manually set formula value in ext table
        ext = requested_item.requested_item_additional_value_ext || requested_item.build_requested_item_additional_value_ext
        ext.formulas = { formula_field.column_name => 'Computed Value' }
        ext.save!

        expect(requested_item.requested_item_additional_value_ext.formulas[formula_field.column_name]).to eq('Computed Value')

        perform_args = {
          field: formula_field,
          dom_type: formula_field.dom_type,
          col_array: [formula_field.column_name],
          is_additional_table: false
        }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)

        requested_item.reload
        expect(requested_item.requested_item_additional_value_ext.formulas[formula_field.column_name]).to be_nil
      end

      it 'handles multiple requested items with formula values' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)

        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)

        # Create multiple requested items with formula values
        requested_items = Array.new(3) do |i|
          sr = create_service_request
          ri = create_catalog_requested_item(sr.id, item.id, 1)
          ext = ri.requested_item_additional_value_ext || ri.build_requested_item_additional_value_ext
          ext.formulas = { formula_field.column_name => "Value #{i}" }
          ext.save!
          ri
        end

        perform_args = {
          field: formula_field,
          dom_type: formula_field.dom_type,
          col_array: [formula_field.column_name],
          is_additional_table: false
        }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)

        requested_items.each do |ri|
          ri.reload
          expect(ri.requested_item_additional_value_ext.formulas[formula_field.column_name]).to be_nil
        end
      end

      it 'preserves other formula field values when deleting one' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)

        item = create_service_item(category.id)
        # Add two formula fields
        item.fields = [
          get_field({ type: :custom_text, formula: true, label: 'Formula One' }),
          get_field({ type: :custom_text, formula: true, label: 'Formula Two' })
        ]
        item.save!

        formula_fields = item.flat_fields.select(&:formula_field?)
        field_to_delete = formula_fields.first
        field_to_keep = formula_fields.second

        service_request = create_service_request
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        ext = requested_item.requested_item_additional_value_ext || requested_item.build_requested_item_additional_value_ext
        ext.formulas = {
          field_to_delete.column_name => 'Delete Me',
          field_to_keep.column_name => 'Keep Me'
        }
        ext.save!

        perform_args = {
          field: field_to_delete,
          dom_type: field_to_delete.dom_type,
          col_array: [field_to_delete.column_name],
          is_additional_table: false
        }
        allow(worker).to receive(:update_downstream_services)
        worker.perform_job(item, perform_args)

        requested_item.reload
        expect(requested_item.requested_item_additional_value_ext.formulas[field_to_delete.column_name]).to be_nil
        expect(requested_item.requested_item_additional_value_ext.formulas[field_to_keep.column_name]).to eq('Keep Me')
      end
    end
  end

  describe '#update_formula_values' do
    it 'removes formula key from formulas JSON using JSON_REMOVE' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)

      item = create_service_item_with_formula_field(category.id)
      formula_field = item.flat_fields.find(&:formula_field?)
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

      ext = requested_item.requested_item_additional_value_ext || requested_item.build_requested_item_additional_value_ext
      ext.formulas = { formula_field.column_name => 'Test Value', 'other_key' => 'Other Value' }
      ext.save!

      worker.update_formula_values([requested_item.id], formula_field.column_name)

      ext.reload
      expect(ext.formulas[formula_field.column_name]).to be_nil
      expect(ext.formulas['other_key']).to eq('Other Value')
    end

    it 'does nothing when items_id_array is empty' do
      expect(Catalog::RequestedItemAdditionalValueExt).not_to receive(:where)
      worker.update_formula_values([], 'formula_str_ri_01')
    end
  end
end

# Tests for CatalogFormservDelete class which inherits from CatalogItem
describe NullifyCustomFields::CatalogFormservDelete, type: :worker do
  let(:worker) { described_class.new }

  describe '#migrate_attachment_field' do
    let(:item) { double('Item', id: 1) }
    let(:field) { double('Field', id: 10, column_name: 'attachment_ri_01', name: 'Test Attachment') }
    let(:catalog_item_fields) { double('CatalogItemFields') }
    let(:db_field) { double('DBField') }

    it 'calls requested_item_scope and processes batches to migrate attachments' do
      # Mock the scope chain for requested items
      requested_item_relation = double('RequestedItemRelation')
      requested_item_batch = double('RequestedItemBatch', ids: [1, 2, 3])

      expect(worker).to receive(:requested_item_scope).with(1).and_return(requested_item_relation)
      expect(requested_item_relation).to receive(:in_batches).and_yield(requested_item_batch)

      # Mock the scope chain for attachments
      attachment_relation = double('AttachmentRelation')
      attachment_batch = double('AttachmentBatch')

      expect(worker).to receive(:helpdesk_attachment_scope).with([1, 2, 3], 'attachment_ri_01').and_return(attachment_relation)
      expect(attachment_relation).to receive(:in_batches).and_yield(attachment_batch)
      expect(attachment_batch).to receive(:update_all).with(parent_type: nil)

      # Mock field deletion
      expect(item).to receive(:delete_field).with(10, false)
      expect(item).to receive(:catalog_item_fields).and_return(catalog_item_fields)
      expect(catalog_item_fields).to receive(:find_by).with(name: 'Test Attachment').and_return(db_field)
      expect(db_field).to receive(:destroy)

      worker.send(:migrate_attachment_field, item, field)
    end

    it 'skips batch when requested_item_ids is empty (line 230 coverage)' do
      requested_item_relation = double('RequestedItemRelation')
      requested_item_batch = double('RequestedItemBatch', ids: [])

      expect(worker).to receive(:requested_item_scope).with(1).and_return(requested_item_relation)
      expect(requested_item_relation).to receive(:in_batches).and_yield(requested_item_batch)

      # Should not call helpdesk_attachment_scope when ids are empty (line 230: next if)
      expect(worker).not_to receive(:helpdesk_attachment_scope)

      # Still deletes the field
      expect(item).to receive(:delete_field).with(10, false)
      expect(item).to receive(:catalog_item_fields).and_return(catalog_item_fields)
      expect(catalog_item_fields).to receive(:find_by).with(name: 'Test Attachment').and_return(nil)

      worker.send(:migrate_attachment_field, item, field)
    end

    it 'handles when db_item_field is nil (line 237 if condition coverage)' do
      requested_item_relation = double('RequestedItemRelation')
      requested_item_batch = double('RequestedItemBatch', ids: [1])
      attachment_relation = double('AttachmentRelation')
      attachment_batch = double('AttachmentBatch')

      expect(worker).to receive(:requested_item_scope).with(1).and_return(requested_item_relation)
      expect(requested_item_relation).to receive(:in_batches).and_yield(requested_item_batch)
      expect(worker).to receive(:helpdesk_attachment_scope).with([1], 'attachment_ri_01').and_return(attachment_relation)
      expect(attachment_relation).to receive(:in_batches).and_yield(attachment_batch)
      expect(attachment_batch).to receive(:update_all).with(parent_type: nil)

      expect(item).to receive(:delete_field).with(10, false)
      expect(item).to receive(:catalog_item_fields).and_return(catalog_item_fields)
      expect(catalog_item_fields).to receive(:find_by).with(name: 'Test Attachment').and_return(nil)

      # Should not call destroy when db_field is nil (line 237)
      worker.send(:migrate_attachment_field, item, field)
    end
  end

  describe '#requested_item_scope' do
    it 'returns scoped query for requested items with given item_id (line 243 coverage)' do
      account = double('Account')
      requested_items = double('RequestedItems')
      scoped = double('Scoped')

      allow(Account).to receive(:current).and_return(account)
      expect(account).to receive(:requested_catalog_items).and_return(requested_items)
      expect(requested_items).to receive(:where).with(item_id: 123).and_return(scoped)
      expect(scoped).to receive(:select).with(:id).and_return('result')

      expect(worker.send(:requested_item_scope, 123)).to eq('result')
    end
  end

  describe '#helpdesk_attachment_scope' do
    it 'returns scoped query for helpdesk attachments with given params (line 247 coverage)' do
      account = double('Account')
      attachments = double('Attachments')
      scoped = double('Scoped')

      allow(Account).to receive(:current).and_return(account)
      expect(account).to receive(:attachments).and_return(attachments)
      expect(attachments).to receive(:where).with(
        attachable_type: 'Catalog::RequestedItem',
        parent_type: 'attachment_ri_01',
        attachable_id: [1, 2, 3]
      ).and_return(scoped)
      expect(scoped).to receive(:select).with(:id).and_return('result')

      expect(worker.send(:helpdesk_attachment_scope, [1, 2, 3], 'attachment_ri_01')).to eq('result')
    end
  end

  describe '#perform' do
    it 'calls migrate_attachment_field when deleted field is an attachment field (line 183 coverage)' do
      # Setup mocks
      scoper = double('Scoper')
      catalog_items = double('CatalogItems')
      attachment_field = double('AttachmentField',
        attachment_field?: true,
        lookup_field?: false
      )
      item = double('Item', id: 1, deleted_fields: [attachment_field])

      # Mock the scoper chain
      allow(worker).to receive(:scoper).and_return(scoper)
      expect(scoper).to receive(:catalog_items).and_return(catalog_items)
      expect(catalog_items).to receive(:find_by).with(id: 1).and_return(item)

      # Expect migrate_attachment_field to be called (line 183)
      expect(worker).to receive(:migrate_attachment_field).with(item, attachment_field)

      # Mock item.save at the end of perform (line 218)
      expect(item).to receive(:save)

      # Execute
      worker.perform(item_id: 1)
    end
  end
end
