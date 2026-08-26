# frozen_string_literal: true
module DocParser
  class HtmlToDocxHelper
    BORDER_COLOR = 'cccccc'
    BORDER_SIZE = '4'
    BORDER_SPACE = '0'
    CELL_WIDTH = '2400'
    CELL_MARGIN = '120'
    SEPARATOR_BORDER_SIZE = '6'

    def self.replace_html_placeholders_with_docx_table(xml_data, html_placeholders, requested_item)
      html_placeholders.each do |placeholder, value|
        rendered_html = Liquid::Template.parse(value['display_label']).render(
          "ticket" => requested_item.service_request,
          "rendering_context" => "document"
        )

        rows = parse_html_table_rows(rendered_html)
        full_table_xml = build_docx_table(rows)

        # Replace ONLY the placeholder, keeping surrounding text
        xml_data = xml_data.gsub(%r{(<w:p [^>]*>.*?<w:t[^>]*>)(.*?)(#{Regexp.escape(placeholder)})(.*?)(</w:t>.*?</w:p>)}m) do
          # Extract parts of the paragraph
          para_start = Regexp.last_match(1)  # <w:p ...><w:t>
          text_before = Regexp.last_match(2) # Text before placeholder
          text_after = Regexp.last_match(4)  # Text after placeholder
          para_end = Regexp.last_match(5)    # </w:t></w:p>

          # **Case 1**: If placeholder is standalone (no surrounding text)
          if text_before.empty? && text_after.empty?
            # Replace the entire paragraph with the table
            full_table_xml
          else
            # **Case 2**: If there's text before/after, split into multiple paragraphs
            para_props = extract_paragraph_properties(para_start + para_end)

            # **1st Paragraph**: Text before placeholder (if any)
            before_para = text_before.empty? ? "" : create_paragraph(para_props, text_before)

            # **2nd Paragraph**: The table
            table_para = full_table_xml

            # **3rd Paragraph**: Text after placeholder (if any)
            after_para = text_after.empty? ? "" : create_paragraph(para_props, text_after)

            # Combine them
            "#{before_para}#{table_para}#{after_para}"
          end
        end
      end

      xml_data
    end

    def self.extract_paragraph_properties(para_xml)
      para_xml.match(/<w:p\s([^>]*)>/)[1] rescue ""
    end

    def self.create_paragraph(properties, text)
      <<~XML.strip
        <w:p #{properties}>
          <w:r>
            <w:t xml:space="preserve">#{text}</w:t>
          </w:r>
        </w:p>
      XML
    end

    def self.parse_html_table_rows(html)
      parsed_html = Nokogiri::HTML.fragment(html)
      parsed_html.css('table tr').map do |row|
        row.css('td, th').map { |cell| CGI.escapeHTML(cell.text.strip) }
      end
    end

    def self.build_docx_table(rows)
      table_xml = start_table
      table_xml += table_properties

      rows.each do |row|
        if row.length == 1 && row.first.strip.empty?
          table_xml += separator_row(3)
          next
        end

        table_xml += build_row(row)
      end

      table_xml + end_table
    end

    def self.start_table
      "<w:tbl xmlns:w='http://schemas.openxmlformats.org/wordprocessingml/2006/main'>"
    end

    def self.end_table
      "</w:tbl>"
    end

    def self.table_properties
      <<~XML.strip
        <w:tblPr>
          <w:tblW w:w="0" w:type="dxa"/>
          <w:tblBorders>
            #{%w[top left bottom right insideH insideV].map { |side| table_border_xml(side) }.join}
          </w:tblBorders>
          <w:tblLayout w:type="fixed"/>
        </w:tblPr>
      XML
    end

    def self.table_border_xml(side)
      "<w:#{side} w:val=\"single\" w:sz=\"#{BORDER_SIZE}\" w:space=\"#{BORDER_SPACE}\" w:color=\"#{BORDER_COLOR}\"/>"
    end

    def self.build_row(cells)
      row_xml = "<w:tr>"
      cells.each do |cell|
        row_xml += build_cell(cell)
      end
      row_xml + "</w:tr>"
    end

    def self.build_cell(content)
      <<~XML.strip
        <w:tc>
          <w:tcPr>
            <w:tcW w:w="#{CELL_WIDTH}" w:type="dxa"/>
            <w:vAlign w:val="center"/>
            <w:tcMar>
              #{%w[top left bottom right].map { |side| cell_margin_xml(side) }.join}
            </w:tcMar>
          </w:tcPr>
          <w:p><w:r><w:t>#{content}</w:t></w:r></w:p>
        </w:tc>
      XML
    end

    def self.cell_margin_xml(side)
      "<w:#{side} w:w=\"#{CELL_MARGIN}\" w:type=\"dxa\"/>"
    end

    def self.separator_row(span)
      <<~XML.strip
        <w:tr>
          <w:tc>
            <w:tcPr>
              <w:gridSpan w:val="#{span}"/>
              <w:tcBorders>
                <w:top w:val="single" w:sz="#{SEPARATOR_BORDER_SIZE}" w:space="0" w:color="#{BORDER_COLOR}"/>
              </w:tcBorders>
            </w:tcPr>
            <w:p><w:r><w:t xml:space="preserve"></w:t></w:r></w:p>
          </w:tc>
        </w:tr>
      XML
    end
    # :nocov:
    def self.add_line_break_before_table(table_xml)
      <<~XML.strip
        <w:p><w:r><w:t xml:space="preserve"></w:t></w:r></w:p>
        #{table_xml}
      XML
    end
    # :nocov:
  end
end
