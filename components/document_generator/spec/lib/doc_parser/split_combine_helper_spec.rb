# frozen_string_literal: true
require 'spec_helper'
RSpec.describe DocParser::SplitCombineHelper do
  describe '.combine_split_placeholders' do
    context 'when there are no placeholders' do
      let(:xml_input) do
        <<~XML
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
            <w:body>
              <w:p>
                <w:r><w:t>No placeholders here</w:t></w:r>
              </w:p>
            </w:body>
          </w:document>
        XML
      end

      it 'returns the same XML' do
        result = described_class.combine_split_placeholders(xml_input)
        expect(Nokogiri::XML(result).to_xml).to include("No placeholders here")
      end
    end

    context 'when placeholders are in single nodes' do
      let(:xml_input) do
        <<~XML
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
            <w:body>
              <w:p>
                <w:r><w:t>{{single_node}}</w:t></w:r>
              </w:p>
            </w:body>
          </w:document>
        XML
      end

      it 'does not modify the placeholder' do
        result = described_class.combine_split_placeholders(xml_input)
        expect(Nokogiri::XML(result).to_xml).to include("{{single_node}}")
      end
    end

    context 'when placeholders are split across nodes' do
      let(:xml_input) do
        <<~XML
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
            <w:body>
              <w:p>
                <w:r><w:t>{{f</w:t></w:r>
                <w:r><w:t>oo}}</w:t></w:r>
              </w:p>
            </w:body>
          </w:document>
        XML
      end

      it 'combines the split placeholder' do
        result = described_class.combine_split_placeholders(xml_input)
        doc = Nokogiri::XML(result)
        expect(doc.xpath('//w:t').map(&:text).join).to include('{{foo}}')
        expect(doc.xpath('//w:t').size).to eq(1)
      end
    end

    context 'when multiple placeholders are split across nodes' do
      let(:xml_input) do
        <<~XML
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
            <w:body>
              <w:p>
                <w:r><w:t>{{fi</w:t></w:r>
                <w:r><w:t>rst}}</w:t></w:r>
                <w:r><w:t> text </w:t></w:r>
                <w:r><w:t>{{se</w:t></w:r>
                <w:r><w:t>cond}}</w:t></w:r>
              </w:p>
            </w:body>
          </w:document>
        XML
      end

      it 'combines all split placeholders' do
        result = described_class.combine_split_placeholders(xml_input)
        doc = Nokogiri::XML(result)
        combined_text = doc.xpath('//w:t').map(&:text).join
        expect(combined_text).to include('{{first}}')
        expect(combined_text).to include('{{second}}')
        expect(doc.xpath('//w:t').size).to eq(3)
        texts = doc.xpath('//w:t').map(&:text)
        expect(texts).to eq(['{{first}}', ' text ', '{{second}}'])
      end
    end

    context 'when placeholder has extra spaces' do
      let(:xml_input) do
        <<~XML
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
            <w:body>
              <w:p>
                <w:r><w:t>{{  spaced  }}</w:t></w:r>
              </w:p>
            </w:body>
          </w:document>
        XML
      end

      it 'normalizes the placeholder spacing' do
        result = described_class.combine_split_placeholders(xml_input)
        expect(Nokogiri::XML(result).to_xml).to include('{{spaced}}')
      end
    end

    context 'when overlapping node ranges are handled' do
      it 'correctly identifies overlap' do
        r1 = (0...5)
        r2 = (3...7)
        expect(described_class.overlaps?(r1, r2)).to be true

        r3 = (6...9)
        expect(described_class.overlaps?(r1, r3)).to be false
      end
    end

    it 'skips paragraphs with no text nodes' do
      xml_input = <<~XML
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:p></w:p>
        </w:document>
      XML

      result = described_class.combine_split_placeholders(xml_input)
      doc = Nokogiri::XML(result)
      expect(doc.xpath('//w:t')).to be_empty
    end

    it 'skips paragraphs without any placeholder matches' do
      xml_input = <<~XML
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:p><w:r><w:t>Just normal text</w:t></w:r></w:p>
        </w:document>
      XML

      result = described_class.combine_split_placeholders(xml_input)
      doc = Nokogiri::XML(result)
      expect(doc.xpath('//w:t').map(&:text)).to eq(['Just normal text'])
    end

    it 'skips unmatched placeholder matches that don’t affect any nodes' do
      # Trick: simulate a paragraph with text, but manually inject a fake match not present in nodes
      allow(described_class).to receive(:find_placeholders).and_return([double(begin: 100, end: 110, to_s: '{{unmatched}}')])

      xml_input = <<~XML
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:p><w:r><w:t>Unrelated text</w:t></w:r></w:p>
        </w:document>
      XML

      result = described_class.combine_split_placeholders(xml_input)
      doc = Nokogiri::XML(result)
      expect(doc.xpath('//w:t').map(&:text)).to eq(['Unrelated text'])
    end

    it 'skips processing when text contains }} Some text with {{' do
      xml_input = <<~XML
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:p>
            <w:r><w:t>}} Some text with {{</w:t></w:r>
          </w:p>
        </w:document>
      XML

      result = described_class.combine_split_placeholders(xml_input)
      doc = Nokogiri::XML(result)

      # Confirm text is unchanged
      texts = doc.xpath('//w:t').map(&:text)
      expect(texts.join).to eq('}} Some text with {{')
    end

    it 'skips reconstruction when no text nodes overlap with matched placeholder' do
      xml_input = <<~XML
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:p>
            <w:r><w:t>{{Some text</w:t></w:r>
            <w:r><w:t>irrelevant}}</w:t></w:r>
          </w:p>
        </w:document>
      XML

      # Create a fake match object
      fake_match = double('MatchData')
      allow(fake_match).to receive(:begin).with(0).and_return(1000)
      allow(fake_match).to receive(:end).with(0).and_return(1010)
      allow(fake_match).to receive(:[]).with(0).and_return('{{fake}}')

      # Stub find_placeholders to return this fake match
      allow(DocParser::SplitCombineHelper).to receive(:find_placeholders).and_return([fake_match])

      result = described_class.combine_split_placeholders(xml_input)
      doc = Nokogiri::XML(result)
      texts = doc.xpath('//w:t').map(&:text)
      expect(texts).to eq(["{{Some text", "irrelevant}}"])
    end
  end
end
