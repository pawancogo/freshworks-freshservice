# frozen_string_literal: true
require_relative '../doc_parser/html_to_docx_helper'

module DocumentGenerator
  class ResolvePlaceholders < DocumentGenerator::Base
    ATTRS = %i(attachment resolved_properties generator_type preview_code template_key)
    attr_accessor(*ATTRS)

    def initialize(args)
      @attachment = Account.current.itil_attachments.find_by(id: args[:attachment_id])
      @resolved_properties = args[:resolved_properties]
      @format = args[:template_key]
      super(args)
    end

    def resolve_placeholders(requested_item)
      generator_rescue do
        prepare_unpublished_requested_document(requested_item)

        Tempfile.create(['input_', '.docx']) do |tempfile|
          prepare_input_docx_file(tempfile)
          replace_placeholders_in_docx(tempfile, requested_item)
          filehandle = File.open(tempfile.path, 'rb')
          create_draft_attachment(tempfile: filehandle)  # :nocov:
        end
      end
    end

    private

    def prepare_input_docx_file(tempfile)
      tempfile.binmode
      tempfile.write(URI.parse(attachment.attachment_url_for_api).open.read)
      tempfile.flush
    end

    def replace_placeholders_in_docx(tempfile, requested_item)
      text_placeholders, html_placeholders, table_placeholders = extract_placeholders
      Zip::File.open(tempfile.path) do |zip_file|
        xml_data = read_document_xml(zip_file)
        return unless xml_data
        xml_data = DocParser::SplitCombineHelper.combine_split_placeholders(xml_data)
        xml_data = replace_text_placeholders(xml_data, text_placeholders, requested_item)
        xml_data = inject_html_tables(xml_data, html_placeholders, requested_item) if html_placeholders.present?
        xml_data = insert_table_at_placeholder(xml_data, requested_item, table_placeholders) if table_placeholders.present?
        zip_file.get_output_stream('word/document.xml') { |f| f.write(xml_data) }
      end
    end

    def extract_placeholders
      text_placeholders = resolved_properties.reject { |_k, v| table_placeholder?(v) || html_placeholder?(v) }
      html_placeholders = resolved_properties.select { |_k, v| html_placeholder?(v) }
      table_placeholders = resolved_properties.select { |_k, v| table_placeholder?(v) }
      [text_placeholders, html_placeholders, table_placeholders]
    end

    def read_document_xml(zip_file)
      entry = zip_file.find { |e| e.name == 'word/document.xml' }
      return nil unless entry
      entry.get_input_stream.read.force_encoding('UTF-8')
    end

    def replace_text_placeholders(xml_data, text_placeholders, requested_item)
      field_maps = build_field_maps(requested_item)
      field_to_placeholder_map = field_maps[:placeholder_map]
      checkbox_fields = field_maps[:checkbox_fields]

      text_placeholders.each do |key, replacement_text|
        # TODO: esm_doc_list_view flag cleanup - After flag removal, this will always use field_to_placeholder_map[key.to_s]
        # The else branch can be removed and placeholder will always come from the map
        placeholder = if field_to_placeholder_map&.key?(key.to_s)
          field_to_placeholder_map[key.to_s]
        else
          key
        end
        formatted_text = checkbox_fields[key.to_s] ? format_checkbox_value(replacement_text) : replacement_text.to_s
        pattern = Regexp.escape(placeholder.to_s)
        xml_data.gsub!(/#{pattern}/, CGI.escapeHTML(formatted_text))
      end
      xml_data
    end

    def format_checkbox_value(replacement_text)
      replacement_text ? "\u2611" : "\u2610"
    end

    def inject_html_tables(xml_data, html_placeholders, requested_item)
      html_placeholders.transform_keys!(&:to_s)
      field_to_docx_placeholder = build_field_maps(requested_item)[:placeholder_map] || {}

      docx_placeholder_payload = {}
      html_placeholders.each do |field_key, field_data|
        docx_placeholder = field_to_docx_placeholder[field_key] || field_key
        table_content = (field_data.is_a?(Hash) && field_data.key?('value')) ? field_data['value'] : field_data
        display_label = requested_item.item.get_placeholder_value_from_mapping(field_key) || ""
        table_content = table_content.dup if table_content.is_a?(Hash) && table_content.frozen?
        table_content['display_label'] = display_label if table_content.is_a?(Hash)
        docx_placeholder_payload[docx_placeholder] = table_content
      end

      DocParser::HtmlToDocxHelper.replace_html_placeholders_with_docx_table(xml_data, docx_placeholder_payload, requested_item)
    end

    # :nocov:
    def prepare_unpublished_requested_document(requested_item)
      unpublished_requested_document = requested_item.requested_documents.active.unpublished.last

      if unpublished_requested_document.present? && unpublished_requested_document.status_signature_awaiting?
        raise Result::Error.new(code: :previous_signature_cancellation_failed) unless unpublished_requested_document.cancel
      end
      # Get or create the requested document
      requested_doc = if unpublished_requested_document.blank? || unpublished_requested_document.terminal_status?
        requested_item.requested_documents.active.unpublished.build(
          template_id: requested_item.item.document_template.id,
          user_id: requested_item.service_request.requested_for,
          restricted: requested_item.item.document_template.restricted
        )
      else
        current_template = requested_item.item.document_template
        if current_template.present? && unpublished_requested_document.template_id != current_template.id
          unpublished_requested_document.template_id = current_template.id
          unpublished_requested_document.restricted = current_template.restricted
        end
        unpublished_requested_document
      end

      # Validate and transform resolved_properties before saving
      if @resolved_properties.present? && @format == 'field_name'
        transformed_props = ::DocumentGenerator::Services::FormFieldValueValidator.validate_and_save(
          @resolved_properties,
          requested_item,
          requested_doc
        )
        # Update @resolved_properties with transformed values (includes preserved table/html placeholders)
        @resolved_properties = transformed_props if transformed_props.present?
      end
      requested_doc.save!

      if unpublished_requested_document.blank? || unpublished_requested_document.terminal_status?
        clear_redis_status(requested_item)
      else
        requested_doc.draft_attachments.destroy_all
      end
    end
    # :nocov:

    def clear_redis_status(requested_item)
      key = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, requested_item.id)
      BaseRedis.remove_key(key)
    end

    def table_placeholder?(value)
      return false unless value.is_a?(Hash)
      value['type'] == 'table' || value[:type] == 'table'
    end

    def html_placeholder?(value)
      return false unless value.is_a?(Hash)
      value['type'] == 'html_table' || value[:type] == 'html_table'
    end

    def build_field_maps(requested_item)
      # TODO: esm_doc_list_view flag cleanup - After removing esm_doc_list_view? flag, only format 'field_name' will be supported.
      # field_to_placeholder_map will always be built when @format(template_key) == 'field_name'
      result = { placeholder_map: {}, checkbox_fields: {} }
      return result unless @format == 'field_name' && requested_item.present?

      document_template = requested_item.item.document_template
      form = document_template&.form
      return result unless form.present? && form.fields.present?

      form.fields.each do |field|
        result[:placeholder_map][field.name] = "{{#{field.label}}}"
        result[:checkbox_fields][field.name] = true if field.type == DocumentTemplateForm::NAME_TO_TYPE[:checkbox]
      end
      result
    end

    def insert_table_at_placeholder(xml_data, requested_item, table_headers)
      field_to_placeholder_map = build_field_maps(requested_item)[:placeholder_map]

      table_headers.each do |placeholder_key, _placeholder_value|
        # Get the actual placeholder string from the document (e.g., "{{Asset}}")
        placeholder_string = if field_to_placeholder_map&.key?(placeholder_key.to_s)
          field_to_placeholder_map[placeholder_key.to_s]
        else
          placeholder_key.to_s
        end

        # Get the table block from template_field_mappings or placeholder_mappings
        generate_table_block = requested_item.item.get_placeholder_value_from_mapping(placeholder_key.to_s) || ""
        temp_doc = DocxTable.new(xml_data)
        temp_doc.add_table(generate_table_block, placeholder_string, requested_item.service_request)
        xml_data = temp_doc.xml_content
      end
      namespaces = { "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main" }
      temp_xml_doc = Nokogiri::XML(xml_data)
      body = temp_xml_doc.at_xpath('//w:body', namespaces)
      if body && requested_item.service_request.requester.config_items.size > ::DocumentGenerator::Constants::MAX_TABLE_ROW_SIZE
        paragraph = Nokogiri::XML::Node.new('w:p', temp_xml_doc)
        run = Nokogiri::XML::Node.new('w:r', temp_xml_doc)
        text_node = Nokogiri::XML::Node.new('w:t', temp_xml_doc)
        text_node.content = I18n.t('admin.placeholders.table_collection_overflow_note', max_table_row_count: DocumentGenerator::Constants::MAX_TABLE_ROW_SIZE)
        run.add_child(text_node)
        paragraph.add_child(run)
        body.add_child(paragraph)
      end
      temp_xml_doc.to_xml
    end
  end
end
