# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../../../document_generator/spec/document_generator_helper.rb'

RSpec.describe Catalog::RequestedItem, type: :model do
  include ::Cmdb::CmdbTestHelper
  include ::Cmdb::ProductHelper
  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper
  include Itil::BoLegoHelper
  include NoteHelper
  include DocumentGeneratorHelper
  include AttachmentHelper

  before_all do
    @category = create_service_category
    @service_request = get_ticket(create_service_request)
    @service_request_with_formula = get_ticket(create_service_request)
  end

  context '#get_item_field_value with formula field' do
    before do
      @account = Account.current
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(@account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(@account).to receive(:support_v2?).and_return(true)
    end

    it 'retrieves formula field value' do
      item = create_service_item_with_formula_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
      formula_field_obj = item.flat_fields.first
      # Manually set formula value
      ext = requested_item.build_requested_item_additional_value_ext
      ext.formulas = { formula_field_obj.column_name => 'item_field_value' }
      ext.save!
      value = requested_item.send(:get_item_field_value, formula_field_obj)
      expect(value).to eq('item_field_value')
    end

    it 'returns nil when requested_item_additional_value_ext is nil' do
      item = create_service_item_with_formula_field(@category.id)
      requested_item = create_catalog_requested_item(@service_request_with_formula.id, item.id, 1)
      formula_field_obj = item.flat_fields.first
      allow(requested_item).to receive(:requested_item_additional_value_ext).and_return(nil)
      value = requested_item.send(:get_item_field_value, formula_field_obj)
      expect(value).to be_nil
    end
  end

  describe '#ci_field_hash for attachment fields' do
    it 'sets field_hash[custom_field_name] to attachment_data_as_links (HTML string) when strip_id is true' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      # make field portal-visible to avoid any filtering in helpers
      field.field_options['visible_in_portal'] = 'true'
      item.save!
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      # ensure requested_item_value exists
      riv = requested_item.build_requested_item_value
      riv.requested_item_id = requested_item.id
      riv.save!
      # create a field attachment
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      field_hash = {}
      requested_item.send(:ci_field_hash, true, field, field_hash, false)
      expected_key = requested_item.send(:strip_item_id, field.name)
      expect(field_hash[expected_key]).to be_a(String)
      expect(field_hash[expected_key]).to include('<a href=')
      expect(field_hash[expected_key]).to include(att.content_file_name)
    end

    it 'sets field_hash with full field name to attachment_data_as_links (HTML string) when strip_id is false' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      riv = requested_item.build_requested_item_value
      riv.requested_item_id = requested_item.id
      riv.save!
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      field_hash = {}
      requested_item.send(:ci_field_hash, false, field, field_hash, false)
      expect(field_hash[field.name]).to be_a(String)
      expect(field_hash[field.name]).to include('<a href=')
      expect(field_hash[field.name]).to include(att.content_file_name)
    end
  end

  describe Catalog::Item, '#fs_portal_editable_fields' do
    subject(:editable_fields) { item.fs_portal_editable_fields }

    let(:item) { Catalog::Item.new }

    let(:requester_editable_field) do
      double('ItemFormField',
        field_options: { requester_can_edit: 'true' },
        field_type: 'custom_text',
        formula_field?: false)
    end

    let(:formula_field) do
      double('ItemFormField',
        field_options: { requester_can_edit: 'false' },
        field_type: 'formula_decimal',
        formula_field?: true)
    end

    let(:non_editable_plain_field) do
      double('ItemFormField',
        field_options: { requester_can_edit: 'false' },
        field_type: 'custom_text',
        formula_field?: false)
    end

    let(:static_rich_text_field) do
      double('ItemFormField',
        field_options: { requester_can_edit: 'true' },
        field_type: Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT,
        formula_field?: false)
    end

    before do
      allow(item).to receive(:fs_portal_visible_fields).and_return(
        [requester_editable_field, formula_field, non_editable_plain_field, static_rich_text_field]
      )
    end

    it 'includes requester-editable custom fields (excluding static rich text)' do
      expect(editable_fields).to include(requester_editable_field)
    end

    it 'includes formula fields even when requester_can_edit is false' do
      expect(editable_fields).to include(formula_field)
    end

    it 'excludes non-formula fields when requester_can_edit is false' do
      expect(editable_fields).not_to include(non_editable_plain_field)
    end

    it 'excludes static rich text even when requester_can_edit is true' do
      expect(editable_fields).not_to include(static_rich_text_field)
    end
  end

  describe '#location_info' do
    let(:requested_item) { described_class.new }

    it 'returns location hash when location_id is present' do
      location = double('Location', id: 42, name: 'HQ Office')
      requested_item.location_id = 42
      allow(requested_item).to receive(:location).and_return(location)

      expect(requested_item.location_info).to eq({ id: 42, name: 'HQ Office' })
    end

    it 'returns nil when location_id is nil' do
      requested_item.location_id = nil

      expect(requested_item.location_info).to be_nil
    end

    it 'returns nil when location record does not exist' do
      requested_item.location_id = 999
      allow(requested_item).to receive(:location).and_return(nil)

      expect(requested_item.location_info).to be_nil
    end
  end
end
