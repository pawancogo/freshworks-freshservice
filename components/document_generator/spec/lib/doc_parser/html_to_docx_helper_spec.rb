# frozen_string_literal: true
require 'spec_helper'
RSpec.describe DocParser::HtmlToDocxHelper do
  include Catalog::ItemHelper

  before_all do
    category = create_service_category
    item = create_service_item(category.id)
    service_request = create_service_request
    @req_item = create_catalog_requested_item(service_request.id, item.id, 1)
  end

  describe '.replace_html_placeholders_with_docx_table' do
    let(:requested_item) { @req_item }

    # A simple HTML table for testing
    let(:simple_html) { '<table><tr><td>Cell1</td><td>Cell2</td></tr></table>' }

    # A single placeholder to test
    let(:placeholder) { '{{placeholder}}' }

    # Prepare a hash of html_placeholders, the key is placeholder text, value is a hash with 'display_label'
    let(:html_placeholders) do
      {
        placeholder => { 'display_label' => simple_html }
      }
    end

    # Helper to get table XML fragment built from simple_html for easy assertion
    def build_expected_table_xml
      rows = [%w[Cell1 Cell2]]
      DocParser::HtmlToDocxHelper.build_docx_table(rows)
    end

    context 'when the placeholder is the only content in the paragraph (standalone)' do
      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="1234">
            <w:r>
              <w:t xml:space="preserve">#{placeholder}</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'replaces the whole paragraph with the table XML' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        expect(result.strip).to eq(build_expected_table_xml)
      end
    end

    context 'when the placeholder has text before it in the same paragraph' do
      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="5678">
            <w:r>
              <w:t xml:space="preserve">Text before #{placeholder}</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'splits the paragraph into before text paragraph, table paragraph, and no after paragraph' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        # It should contain three concatenated parts:
        # 1. Paragraph with "Text before "
        # 2. The table XML
        # 3. No after paragraph since none exists

        # Extract paragraph properties string from original input for consistency
        para_props = described_class.extract_paragraph_properties('<w:p w:rsidR="5678"></w:p>')

        before_para = described_class.create_paragraph(para_props, "Text before ")
        table_para = build_expected_table_xml
        after_para = ""

        expect(result.strip).to eq("#{before_para}#{table_para}#{after_para}")
      end
    end

    context 'when the placeholder has text after it in the same paragraph' do
      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="abcd">
            <w:r>
              <w:t xml:space="preserve">#{placeholder} Text after</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'splits the paragraph into table paragraph and after text paragraph' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        para_props = described_class.extract_paragraph_properties('<w:p w:rsidR="abcd"></w:p>')

        before_para = ""
        table_para = build_expected_table_xml
        after_para = described_class.create_paragraph(para_props, " Text after")

        expect(result.strip).to eq("#{before_para}#{table_para}#{after_para}")
      end
    end

    context 'when the placeholder has text before and after it in the same paragraph' do
      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="ef01">
            <w:r>
              <w:t xml:space="preserve">Before #{placeholder} After</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'splits the paragraph into before text paragraph, table paragraph, and after text paragraph' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        para_props = described_class.extract_paragraph_properties('<w:p w:rsidR="ef01"></w:p>')

        before_para = described_class.create_paragraph(para_props, "Before ")
        table_para = build_expected_table_xml
        after_para = described_class.create_paragraph(para_props, " After")

        expect(result.strip).to eq("#{before_para}#{table_para}#{after_para}")
      end
    end

    context 'when the placeholder does not exist in the xml_data' do
      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="nope">
            <w:r>
              <w:t xml:space="preserve">No placeholder here</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'returns the original xml_data unchanged' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        expect(result).to eq(xml_input)
      end
    end

    context 'when multiple placeholders exist in the xml_data' do
      let(:other_placeholder) { '{{other_placeholder}}' }
      let(:other_html) { '<table><tr><td>Other1</td></tr></table>' }
      let(:html_placeholders) do
        {
          placeholder => { 'display_label' => simple_html },
          other_placeholder => { 'display_label' => other_html }
        }
      end

      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="multi1">
            <w:r>
              <w:t xml:space="preserve">Start #{placeholder} End</w:t>
            </w:r>
          </w:p>
          <w:p w:rsidR="multi2">
            <w:r>
              <w:t xml:space="preserve">#{other_placeholder}</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'replaces all placeholders with their respective tables' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)

        para_props1 = described_class.extract_paragraph_properties('<w:p w:rsidR="multi1"></w:p>')
        before_para1 = described_class.create_paragraph(para_props1, "Start ")
        table_para1 = described_class.build_docx_table([%w[Cell1 Cell2]])
        after_para1 = described_class.create_paragraph(para_props1, " End")

        para_props2 = described_class.extract_paragraph_properties('<w:p w:rsidR="multi2"></w:p>')
        empty_para = described_class.create_paragraph(para_props2, '')
        table_para2 = described_class.build_docx_table([['Other1']])

        expected = "#{before_para1}#{table_para1}#{after_para1}\n#{empty_para}#{table_para2}"
        expect(result.strip).to eq(expected.strip)
      end
    end

    context 'when a row has only one empty cell' do
      it 'inserts a separator row' do
        rows = [['']] # One row with a single empty string (should trigger separator)
        table_xml = described_class.build_docx_table(rows)
        expect(table_xml).to include('<w:gridSpan w:val="3"/>') # from separator_row
        expect(table_xml).to include('<w:tbl') # ensures it's a table
        expect(table_xml).to end_with('</w:tbl>')
      end
    end

    context 'when HTML contains special characters that need escaping' do
      let(:html_with_special_chars) do
        '<table><tr><td>&</td><td>Hello >< world </td><td>"Quote"</td></tr></table>'
      end

      let(:escaped_cells) do
        ['&amp;', 'Hello &gt;&lt; world', '&quot;Quote&quot;']
      end

      let(:html_placeholders) do
        {
          placeholder => { 'display_label' => html_with_special_chars }
        }
      end

      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="esc1">
            <w:r>
              <w:t xml:space="preserve">#{placeholder}</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'escapes HTML-sensitive characters in table content' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        escaped_cells.each do |escaped|
          expect(result.include?(escaped)).to be_truthy
        end
      end
    end

    context 'when HTML contains potentially malicious script tags (XSS)' do
      let(:html_with_script) do
        '<table><tr><td><script>alert("XSS")</script></td></tr></table>'
      end

      let(:escaped_script) { 'alert(&quot;XSS&quot;)' }

      let(:html_placeholders) do
        {
          placeholder => { 'display_label' => html_with_script }
        }
      end

      let(:xml_input) do
        <<~XML
          <w:p w:rsidR="xss1">
            <w:r>
              <w:t xml:space="preserve">#{placeholder}</w:t>
            </w:r>
          </w:p>
        XML
      end

      it 'escapes script tags to prevent XSS content from being rendered as code' do
        result = described_class.replace_html_placeholders_with_docx_table(xml_input, html_placeholders, requested_item)
        expect(result.include?(escaped_script)).to be_truthy
        expect(result.include?('<script>')).to be_falsey
      end
    end
  end
end
