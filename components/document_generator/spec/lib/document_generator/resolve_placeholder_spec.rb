# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::ResolvePlaceholders, type: :unit do
  include WorkspaceHelper
  include DocumentGeneratorHelper
  include ::Cmdb::CmdbTestHelper
  before { setup }

  let(:instance) { described_class.new({}) }

  def setup
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  context 'prepare_unpublished_requested_document when reusing existing document (template sync lines 119-123)' do
    before do
      doc_template_configs = { signature_info: [build_signer(order: 0)] }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs })
      build_request_item
    end

    it 'updates template_id and restricted when existing requested_document has different template than catalog item' do
      # Catalog item uses @document (current template). Create a second "old" template and
      # an existing requested_document pointing at it (stale). prepare_unpublished_requested_document
      # should sync to current template (lines 119-122 executed).
      current_template_id = @document.id
      @document.update_column(:restricted, true)
      old_template = build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, name: 'Old Template' })
      requested_for_id = @catalog_requested_item.service_request.requested_for
      existing_doc = build_requested_document(
        template_id: old_template.id,
        user_id: requested_for_id,
        requested_item_id: @catalog_requested_item.id,
        status: :default,
        note_id: nil
      )
      existing_doc.update_columns(template_id: old_template.id, restricted: false)
      # Catalog item still has template_id = current_template_id (set in build_request_item)
      instance = described_class.new(attachment_id: DocumentTemplate.find(current_template_id).attachment.id, resolved_properties: {}, template_key: nil)
      instance.send(:prepare_unpublished_requested_document, @catalog_requested_item)

      existing_doc.reload
      expect(existing_doc.template_id).to eq(current_template_id)
      expect(existing_doc.restricted).to eq(true)
    end

    it 'does not update when template_id already matches catalog item template' do
      requested_for_id = @catalog_requested_item.service_request.requested_for
      existing_doc = build_requested_document(
        template_id: @document.id,
        user_id: requested_for_id,
        requested_item_id: @catalog_requested_item.id,
        status: :default,
        note_id: nil
      )
      original_template_id = existing_doc.template_id
      original_restricted = existing_doc.restricted

      instance = described_class.new(attachment_id: @document.attachment.id, resolved_properties: {}, template_key: nil)
      instance.send(:prepare_unpublished_requested_document, @catalog_requested_item)

      existing_doc.reload
      expect(existing_doc.template_id).to eq(original_template_id)
      expect(existing_doc.restricted).to eq(original_restricted)
    end

    it 'does not update when current_template (catalog item document_template) is nil' do
      requested_for_id = @catalog_requested_item.service_request.requested_for
      existing_doc = build_requested_document(
        template_id: @document.id,
        user_id: requested_for_id,
        requested_item_id: @catalog_requested_item.id,
        status: :default,
        note_id: nil
      )
      original_template_id = existing_doc.template_id
      allow(@catalog_requested_item.item).to receive(:document_template).and_return(nil)

      instance = described_class.new(attachment_id: @document.attachment.id, resolved_properties: {}, template_key: nil)
      instance.send(:prepare_unpublished_requested_document, @catalog_requested_item)

      existing_doc.reload
      expect(existing_doc.template_id).to eq(original_template_id)
    end
  end

  context 'redis' do
    before do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true , configs: doc_template_configs})
      build_request_item
    end

    it 'clears redis status' do
      key = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      expect(BaseRedis).to receive(:remove_key).with(key)
      instance.send(:clear_redis_status, @catalog_requested_item)
    end
  end

  context 'insert_table_at_placeholder' do
    before do
      allow(::CloudAdapter::Cdn).to receive(:cdn_enabled?).and_return(false)
      doc_template_configs = {
        placeholders: ['{{current.date}}', '{{bank_address}}', '{{table_placeholder}}'],
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs })

      # Set up configs with proper doc_field_mapping for table
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: {
          '{{current.date}}' => '{{current_date}}',
          '{{bank_address}}' => 'Bank Name',
          '{{table_placeholder}}' => '{% wordtable headers="[{"name":"asset_state_54","label":"Asset State"}]" collection="service_request.requester.config_items" %} {% endwordtable %}'
        }
      }
      build_request_item(configs)
    end

    it 'adds overflow note when config_items exceed MAX_TABLE_ROW_SIZE' do
      # Stub the constant to a smaller value to avoid creating many config items
      stub_const('DocumentGenerator::Constants::MAX_TABLE_ROW_SIZE', 2)

      # Create more than the stubbed MAX_TABLE_ROW_SIZE config_items
      requester = @catalog_requested_item.service_request.requester
      (::DocumentGenerator::Constants::MAX_TABLE_ROW_SIZE + 1).times do
        create_config_item({workspace_id: @primary_ws.display_id, ci_type_id: ::Cmdb::CiType.services.id, user_id: requester.id})
      end

      xml_data = '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body></w:body></w:document>'
      table_headers = { '{{table_placeholder}}' => { 'type' => 'table' } }

      result = instance.send(:insert_table_at_placeholder, xml_data, @catalog_requested_item, table_headers)
      expect(result).to include(::I18n.t('admin.placeholders.table_collection_overflow_note', max_table_row_count: ::DocumentGenerator::Constants::MAX_TABLE_ROW_SIZE))
    end
  end

  context 'inject_html_tables' do
    before do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true , configs: doc_template_configs})
      build_request_item
    end

    it 'uses placeholder_mappings' do
      placeholder_mappings = {
        '{{html_table_placeholder}}' => ['HTML Table Label', true]
      }
      @catalog_requested_item.item.doc_template = placeholder_mappings
      @catalog_requested_item.item.save!
      @catalog_requested_item.item.reload

      html_placeholders = {
        '{{html_table_placeholder}}' => { 'type' => 'html_table', 'data' => [] }
      }

      xml_data = '<w:document><w:body><w:p>{{html_table_placeholder}}</w:p></w:body></w:document>'

      allow(DocParser::HtmlToDocxHelper).to receive(:replace_html_placeholders_with_docx_table)

      instance.send(:inject_html_tables, xml_data, html_placeholders, @catalog_requested_item)

      expect(html_placeholders['{{html_table_placeholder}}']['display_label']).to eq('HTML Table Label')
      expect(DocParser::HtmlToDocxHelper).to have_received(:replace_html_placeholders_with_docx_table)
        .with(xml_data, html_placeholders, @catalog_requested_item)
    end
  end

  context 'insert_table_at_placeholder' do
    before do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true , configs: doc_template_configs})
      build_request_item
    end

    it 'uses placeholder_mappings' do
      placeholder_mappings = {
        '{{table_placeholder}}' => ['Table Block Content', true]
      }
      @catalog_requested_item.item.doc_template = placeholder_mappings
      @catalog_requested_item.item.save!
      @catalog_requested_item.item.reload

      table_headers = {
        '{{table_placeholder}}' => { 'type' => 'table', 'data' => [] }
      }

      xml_data = '<w:document><w:body><w:p>{{table_placeholder}}</w:p></w:body></w:document>'

      # Mock DocxTable to avoid complex dependencies
      mock_docx_table = double('DocxTable')
      allow(DocumentGenerator::DocxTable).to receive(:new).with(xml_data).and_return(mock_docx_table)
      allow(mock_docx_table).to receive(:add_table).with('Table Block Content', '{{table_placeholder}}', @catalog_requested_item.service_request)
      allow(mock_docx_table).to receive(:xml_content).and_return(xml_data)

      instance.send(:insert_table_at_placeholder, xml_data, @catalog_requested_item, table_headers)

      expect(DocumentGenerator::DocxTable).to have_received(:new).with(xml_data)
      expect(mock_docx_table).to have_received(:add_table).with('Table Block Content', '{{table_placeholder}}', @catalog_requested_item.service_request)
    end
  end

  context 'replace_text_placeholders with template_key field_name' do
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      doc_template_configs = {
        placeholders: ['{{Customer Name}}', '{{Amount}}'],
        signature_info: []
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs })
      # Create form with fields
      doc_template = @document
      stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
      form = doc_template.build_form(name: 'Test Form', account_id: Account.current.id)
      form.fields = [
        { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: true, column_type_blob: true, default: false },
        { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      doc_template.reload
      build_request_item
    end

    it 'converts field_name keys to placeholders when template_key is field_name' do
      instance = described_class.new({
        attachment_id: @document.attachment.id,
        resolved_properties: {
          'cf_customer_name' => 'John Doe',
          'cf_amount' => '100.50'
        },
        template_key: 'field_name'
      })

      xml_data = +'<w:document><w:body><w:p>{{Customer Name}}</w:p><w:p>{{Amount}}</w:p></w:body></w:document>'
      text_placeholders = {
        'cf_customer_name' => 'John Doe',
        'cf_amount' => '100.50'
      }

      result = instance.send(:replace_text_placeholders, xml_data, text_placeholders, @catalog_requested_item)

      expect(result).to include('John Doe')
      expect(result).to include('100.50')
      expect(result).not_to include('{{Customer Name}}')
      expect(result).not_to include('{{Amount}}')
    end

    it 'uses key directly when template_key is not field_name' do
      instance = described_class.new({
        attachment_id: @document.attachment.id,
        resolved_properties: {
          '{{Customer Name}}' => 'John Doe',
          '{{Amount}}' => '100.50'
        },
        template_key: nil
      })

      xml_data = +'<w:document><w:body><w:p>{{Customer Name}}</w:p><w:p>{{Amount}}</w:p></w:body></w:document>'
      text_placeholders = {
        '{{Customer Name}}' => 'John Doe',
        '{{Amount}}' => '100.50'
      }

      result = instance.send(:replace_text_placeholders, xml_data, text_placeholders, @catalog_requested_item)

      expect(result).to include('John Doe')
      expect(result).to include('100.50')
      expect(result).not_to include('{{Customer Name}}')
      expect(result).not_to include('{{Amount}}')
    end

    it 'handles missing field_name in form gracefully' do
      instance = described_class.new({
        attachment_id: @document.attachment.id,
        resolved_properties: {
          'cf_nonexistent' => 'Some Value'
        },
        template_key: 'field_name'
      })

      xml_data = +'<w:document><w:body><w:p>{{Customer Name}}</w:p></w:body></w:document>'
      text_placeholders = {
        'cf_nonexistent' => 'Some Value'
      }

      result = instance.send(:replace_text_placeholders, xml_data, text_placeholders, @catalog_requested_item)

      # Should not replace anything since field doesn't exist in form
      expect(result).to include('{{Customer Name}}')
      expect(result).not_to include('Some Value')
    end

    it 'escapes HTML in replacement text' do
      instance = described_class.new({
        attachment_id: @document.attachment.id,
        resolved_properties: {
          'cf_customer_name' => '<script>alert("xss")</script>John'
        },
        template_key: 'field_name'
      })

      xml_data = +'<w:document><w:body><w:p>{{Customer Name}}</w:p></w:body></w:document>'
      text_placeholders = {
        'cf_customer_name' => '<script>alert("xss")</script>John'
      }

      result = instance.send(:replace_text_placeholders, xml_data, text_placeholders, @catalog_requested_item)

      # HTML should be escaped
      expect(result).to include('&lt;script&gt;')
      expect(result).not_to include('<script>')
    end
  end
end
