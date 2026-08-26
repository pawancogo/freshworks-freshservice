# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Catalog::RequestedItem, type: :model do
  include ::Cmdb::CmdbTestHelper
  include ::Cmdb::ProductHelper
  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  before_all do
    @category = create_service_category
    @service_request = get_ticket(create_service_request)
  end

  describe '#custom_fields_hash for attachment fields with context parameter' do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it 'should return attachment HTML links when context is :email (default)' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      attachment_field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      # Create actual attachments
      att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: attachment_field.column_name)
      att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: attachment_field.column_name)

      custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, context: :email)
      result = custom_fields_hash[attachment_field.name]

      # Should return HTML links
      expect(result).to be_a(String)
      expect(result).to include('<a href=')
      expect(result).to include('</a>')
      expect(result).to include(att1.content_file_name)
      expect(result).to include(att2.content_file_name)
    end

    it 'should return plain attachment filenames when context is :document' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      attachment_field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      # Create actual attachments
      att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: attachment_field.column_name)
      att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: attachment_field.column_name)

      custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, context: :document)
      result = custom_fields_hash[attachment_field.name]

      # Should return plain filenames separated by comma
      expect(result).to be_a(String)
      expect(result).not_to include('<a href=')
      expect(result).not_to include('</a>')
      expect(result).to include(att1.content_file_name)
      expect(result).to include(att2.content_file_name)
      expect(result).to include(', ')
    end

    it 'should return sanitized RTE content (plain text) when context is :document' do
      Sidekiq::Testing.inline! do
        item = create_service_item(@category.id)
        rte_field = get_field({ type: :custom_rich_text, label: 'RTE Field' })
        item.fields = [rte_field]
        item.save!
        item.reload

        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        # Set RTE field with HTML content
        rte_field_obj = item.flat_fields.find(&:rich_text_field?)
        requested_item.build_requested_item_additional_value_ext
        html_content = '<table><tr><th>Header</th></tr><tr><td>Data</td></tr></table><p>This is <strong>bold</strong> text</p>'
        requested_item.requested_item_additional_value_ext.send("#{rte_field_obj.column_name}=", html_content)
        requested_item.requested_item_additional_value_ext.save!

        custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, context: :document)
        result = custom_fields_hash[rte_field_obj.name]

        # Should return sanitized plain text
        expect(result).to be_a(String)
        expect(result).to include('Header')
        expect(result).to include('Data')
        expect(result).to include('bold')
        expect(result).not_to include('<table>')
        expect(result).not_to include('<th>')
        expect(result).not_to include('<p>')
        expect(result).not_to include('<strong>')
      end
    end

    it 'should preserve RTE HTML when context is :email (default)' do
      Sidekiq::Testing.inline! do
        item = create_service_item(@category.id)
        rte_field = get_field({ type: :custom_rich_text, label: 'RTE Field' })
        item.fields = [rte_field]
        item.save!
        item.reload

        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

        # Set RTE field with HTML content
        rte_field_obj = item.flat_fields.find(&:rich_text_field?)
        requested_item.build_requested_item_additional_value_ext
        html_content = '<p>This is <strong>bold</strong> and <em>italic</em> text</p>'
        requested_item.requested_item_additional_value_ext.send("#{rte_field_obj.column_name}=", html_content)
        requested_item.requested_item_additional_value_ext.save!

        custom_fields_hash = requested_item.custom_fields_hash(strip_id: false, context: :email)
        result = custom_fields_hash[rte_field_obj.name]

        # Should preserve HTML
        expect(result).to be_a(String)
        expect(result).to include('<p>')
        expect(result).to include('<strong>')
        expect(result).to include('<em>')
        expect(result).to include('bold')
        expect(result).to include('italic')
      end
    end
  end

  describe '#attachment_file_names' do
    it 'returns nil when there are no attachments for the field' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      result = requested_item.attachment_file_names(field)
      expect(result).to be_nil
    end

    it 'returns single file name when one attachment exists' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      result = requested_item.attachment_file_names(field)
      expect(result).to eq('image33kb.jpg')
    end

    it 'returns comma-separated file names when multiple attachments exist' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)

      att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
      att2.content_file_name = 'sample.pdf'
      att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      result = requested_item.attachment_file_names(field)
      expect(result).to eq('image33kb.jpg, sample.pdf')
    end

    it 'preserves special characters in file names' do
      item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2)
      field = item.flat_fields.find(&:attachment_field?)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      att = build_fixture_attachment('/image33kb.jpg', :attachments)
      att.content_file_name = 'report & summary (final).pdf'
      att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      result = requested_item.attachment_file_names(field)
      expect(result).to eq('report & summary (final).pdf')
    end
  end
end
