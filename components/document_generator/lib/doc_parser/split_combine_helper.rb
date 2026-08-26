# frozen_string_literal: true
module DocParser
  class SplitCombineHelper
    def self.combine_split_placeholders(xml_content)
      doc = Nokogiri::XML(xml_content)

      doc.xpath('//w:p').each do |paragraph|
        text_nodes = paragraph.xpath('.//w:t')
        next if text_nodes.empty?

        full_text = text_nodes.map(&:text).join

        next unless full_text.include?('{{') && full_text.include?('}}')

        matches = find_placeholders(full_text)
        next if matches.empty?

        node_positions = extract_node_positions(text_nodes)
        reconstruct_placeholders(text_nodes, matches, node_positions)
      end

      doc.to_xml
    end

    def self.find_placeholders(full_text)
      full_text.to_enum(:scan, /\{\{.*?\}\}/).map { Regexp.last_match }
    end

    def self.extract_node_positions(text_nodes)
      node_positions = []
      char_index = 0
      text_nodes.each do |node|
        len = node.text.length
        node_positions << { node: node, range: (char_index...(char_index + len)) }
        char_index += len
      end
      node_positions
    end

    def self.reconstruct_placeholders(text_nodes, matches, node_positions)
      matches.reverse_each do |match|
        start_pos = match.begin(0)
        end_pos = match.end(0)

        affected = node_positions.select do |entry|
          overlaps?(entry[:range], start_pos...end_pos)
        end

        next if affected.empty?

        # Extract and normalize the placeholder text
        placeholder_text = match[0]
        cleaned_placeholder = normalize_placeholder(placeholder_text)

        # Determine prefix and suffix text outside the match range
        pre_text = affected.first[:node].text[0...(start_pos - affected.first[:range].begin)]
        post_text = affected.last[:node].text[(end_pos - affected.last[:range].begin)..-1]

        new_text = pre_text + cleaned_placeholder + post_text
        affected.first[:node].content = new_text
        affected[1..].each { |entry| entry[:node].remove }
      end
    end

    def self.normalize_placeholder(text)
      content = text[2..-3] # remove {{ and }}
      cleaned = content.strip.gsub(/\s+/, ' ') # collapse spaces
      "{{#{cleaned}}}"
    end

    def self.overlaps?(range1, range2)
      range1.cover?(range2.begin) || range2.cover?(range1.begin)
    end
  end
end
