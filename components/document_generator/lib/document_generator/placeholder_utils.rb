# frozen_string_literal: true

module DocumentGenerator
  module PlaceholderUtils
    module_function

    def extract_placeholders(attachment)
      placeholders = extract_placeholders_from_docx(attachment)
      DocumentGenerator::PlaceholderValidator.new.validate_placeholders(placeholders)
    rescue StandardError => e
      Result::ErrorHandler.call(e, silent: true)
    end

    def extract_placeholders_from_docx_new(attachment)
      Result.success(extract_placeholders_from_docx(attachment))
    rescue StandardError => e
      Result::ErrorHandler.call(e, silent: true)
    end

    def extract_placeholders_from_docx(attachment)
      result = nil
      Tempfile.create(['input_', '.docx']) do |tempfile|
        write_attachment_to_tempfile(attachment, tempfile)
        result = parse_docx_placeholders(tempfile.path)
      end
      result
    end

    def write_attachment_to_tempfile(attachment, tempfile)
      tempfile.binmode
      tempfile.write(URI.parse(attachment.attachment_url_for_api).open.read)
      tempfile.flush
    end

    def parse_docx_placeholders(docx_path)
      result = extract_docx_xml(docx_path)
      return [] unless result.success?
      xml_content = result.value
      text = xml_content.scan(%r{<w:t[^>]*>(.*?)</w:t>}m).flatten.join('')
      text.scan(/\{\{([^{}]+?)\}\}/).flatten.uniq.map { |placeholder| "{{#{CGI.unescapeHTML(placeholder).strip.gsub(/\s+/, ' ')}}}" }
    end

    def extract_docx_xml(docx_path)
      begin
        Zip::File.open(docx_path) do |zip_file|
          entry = zip_file.find { |e| e.name == 'word/document.xml' }
          raise Result::Error.new(code: :invalid_docx, message: "The uploaded DOCX file is missing internal content (word/document.xml)") unless entry
          Result.success(safe_utf8(entry.get_input_stream.read))
        end
      rescue Zip::Error, IOError, ArgumentError => e
        Rails.logger.error("Failed to extract DOCX XML: #{e.message}")
        raise Result::Error.new(code: :invalid_docx, message: "The DOCX file is invalid: #{e.message}")
      end
    end

    def safe_utf8(str)
      str.force_encoding('UTF-8')
      str.encode('UTF-8', invalid: :replace, undef: :replace, replace: '')
    end
  end
end
