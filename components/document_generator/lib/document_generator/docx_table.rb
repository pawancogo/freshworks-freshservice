# frozen_string_literal: true
require 'docx'

module DocumentGenerator
  class DocxTable < Docx::Document
    attr_accessor :xml_content

    def initialize(xml_content)
      @xml_content = xml_content
    end

    def self.open_with_xml_content(file_path)
      document = new(file_path)
      document.load_xml_content(file_path)
      document
    end

    def load_xml_content(file_path)
      Zip::File.open(file_path) do |zip|
        entry = zip.glob('word/document.xml').first
        @xml_content = entry.get_input_stream.read if entry
      end
    end

    def add_table(table_block, placeholder, ticket)
      xml = Nokogiri::XML(@xml_content)
      begin
        table_block = table_block.gsub(/{%\s*wordtable\b/, "{% wordtable xml_content=\"{{ XML_CONTENT }}\"")
        table_node = Liquid::Template.parse(table_block).render(
          "ticket" => ticket,
          "rendering_context" => "document"
        )
        table_node = table_node.gsub("{{ XML_CONTENT }}", CGI.escapeHTML(xml.to_s))
      rescue Liquid::Error, Liquid::SyntaxError => e
        Rails.logger.error "Exception occured while resolving the table block: #{e.message}"
        return
      end
      namespaces = { "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main" }
      xpath = "//w:p[w:r/w:t[contains(text(), '#{placeholder}')]]"
      paragraph_node = xml.at_xpath(xpath, namespaces)
      if paragraph_node
        text_node = paragraph_node.at_xpath(".//w:r/w:t[contains(text(), '#{placeholder}')]", namespaces)
        text_node.remove
        paragraph_node.add_next_sibling(table_node)
      end
      @xml_content = xml.to_xml
    end

    def save_with_table(path)
      Zip::File.open(path, Zip::File::CREATE) do |zip|
        zip.get_output_stream('word/document.xml') { |f| f.write(@xml_content) }
      end
    end
  end
end
