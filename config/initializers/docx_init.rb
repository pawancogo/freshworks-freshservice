# frozen_string_literal: true

=begin
  This class is responsible to override the docx class initialize method - Paragraph.
  It should correct the corrupted text nodes in paragraphs.
=end
require 'docx/containers'

module Docx
  module Elements
    module Containers
      class Paragraph
        PLACEHOLDER_REGEX = /\{\{(.*?)\}\}/

=begin
  @param [w:body/w:p tag - Nokogiri Object] :node
  @param [Hash] :document_properties
  This method overrides the existing initialize in docx gem Paragraph class.
  We have called the validate_placeholder_content method which is responsible for
  correcting the corrupted text nodes in paragraphs.
=end
        def initialize(node, document_properties = {})
          @node = node
          @properties_tag = 'pPr'
          @document_properties = document_properties
          @font_size = @document_properties[:font_size]
          validate_placeholder_content
        end

=begin
  This method detect and replace the corrupted nodes if any exists.
=end
        def validate_placeholder_content
          placeholder_position_hash = detect_placeholder_positions
          content_size = [0]
          text_runs.each_with_index do |text_node, index|
            content_size[index + 1] = text_node.text.length + (index.zero? ? 0 : content_size[index])
          end
          content_size.pop
          placeholder_position_hash.each do |placeholder, placeholder_positions|
            placeholder_positions.each do |p_start_index|
              p_end_index = (p_start_index + placeholder.length - 1)
              tn_start_index = content_size.index(content_size.select { |size| size <= p_start_index }.max)
              tn_end_index = content_size.index(content_size.select { |size| size <= p_end_index }.max)
              next if tn_start_index == tn_end_index
              replace_incorrect_placeholder_content(placeholder, tn_start_index, tn_end_index, (content_size[tn_start_index] - p_start_index).abs,  p_end_index - content_size[tn_end_index])
            end
          end
        end
=begin
  This method detect the placeholder's starting index and return the starting index in array.
  Ex: Assumptions : text = 'This is Placeholder Text with {{Placeholder}} {{Text}} {{Placeholder}}'
      It will detect the placeholder's starting index from the given text.
      Here, starting index of '{{Placeholder}}' => [30, 55], '{{Text}}' => [46]
  @return [Hash]
  Ex: {'{{Placeholder}}' => [30, 55], '{{Text}}' => [46]}
=end
        def detect_placeholder_positions
          text.scan(PLACEHOLDER_REGEX).flatten.uniq.each_with_object({}) do |placeholder, placeholder_hash|
            next if placeholder.include?('{') || placeholder.include?('}')
            placeholder_text = "{{#{placeholder}}}"
            current_index = text.index(placeholder_text)
            arr_of_index = [current_index]
            while !current_index.nil?
              current_index = text.index(placeholder_text, current_index + 1)
              arr_of_index << current_index unless current_index.nil? 
            end
            placeholder_hash[placeholder_text] = arr_of_index
          end
        end
=begin
  @param [String] :placeholder
  @param [Integer] :start_index, end_index, p_start_index, p_end_index
  This Method replaces below :
    1. Corrupted text nodes content with empty string
    2. Proper Placeholder content within the same text node
  Ex: Assume we have a array of text nodes content as text_runs = ['This is ', 'Placeh', 'older Text', 'with ', '{{', 'Place', 'holder}}' , '{{Text}}', '{{Placeholder}}']
    Here if you see, the '{{placeholder}}' is not available in the same text node. We need to merge the content of indexes - text_runs[5], text_runs[6], text_runs[7].
    So We will replace the content as below:
      1. text_runs[5] = '{{Placeholder}}'
      2. text_runs[6] = ''
      3. text_runs[7] = ''
=end
        def replace_incorrect_placeholder_content(placeholder, start_index, end_index, p_start_index, p_end_index)
          for index in (start_index)..(end_index)
            if index == start_index
              current_text = text_runs[index].text.to_s
              current_text[p_start_index..-1] = placeholder
              text_runs[index].text = current_text
            elsif index == end_index
              current_text = text_runs[index].text.to_s
              current_text[0..p_end_index] = ' ' * (p_end_index + 1)   # Adding space for removed characters
              text_runs[index].text = current_text
            else
              text_runs[index].text = ''
            end
          end
        end
      end
    end
  end
end
