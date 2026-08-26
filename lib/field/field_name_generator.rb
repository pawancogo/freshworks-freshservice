# frozen_string_literal: true

module Field
  # Field Name Generator
  # Generates unique field names with proper formatting, prefix, account ID suffix,
  # and numbered suffixes when duplicates are found
  class FieldNameGenerator
    def initialize(existing_field_names, options = {})
      @existing_field_names = Set.new(existing_field_names)
      @suffix = options[:suffix] || ''
      @prefix = options[:prefix] || ''
      @unique_name = options[:unique_name]
    end

    # Generates a unique field name from a label
    # @param label [String] The field label to convert to a field name
    # @return [String] A unique, properly formatted field name
    def generate(label)
      base_name = format_field_name(label)
      unique_name ? generate_unique_name(base_name) : "#{base_name}#{suffix}"
    end

    private

    attr_reader :existing_field_names, :suffix, :prefix, :unique_name

    # Formats a label into a proper field name base (without account ID)
    # @param label [String] The label to format
    # @return [String] Formatted field name base (without account ID)
    def format_field_name(label)
      formatted_label = label.gsub(/[^ _0-9a-zA-Z]+/, "")
      formatted_label = "rand#{rand(9999_9999)}" if formatted_label.blank?
      # add cf_ prefix if label starts with a number or underscore for non prefix fields
      @prefix = 'cf_' if prefix.empty? && formatted_label.match?(/^[0-9_ ]/)
      formatted_label = prefix + formatted_label
      # remove trailing space, replace white spaces with underscores, remove special characters, downcase, remove redundant underscores, remove trailing underscore
      "#{formatted_label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}".squeeze('_').gsub(/_$/, '')
    end

    # Generates a unique field name by adding account ID and numbered suffixes if needed
    # @param base_name [String] The formatted base name (without account ID)
    # @return [String] A unique field name with account ID suffix
    def generate_unique_name(base_name)
      name_with_suffix = "#{base_name}#{suffix}"
      # comparing with and without suffix to ensure uniqueness among default and custom fields
      return name_with_suffix unless name_taken?(name_with_suffix) || name_taken?(base_name)

      counter = 1
      loop do
        candidate_name = "#{base_name}_#{counter}"
        candidate_name_with_suffix = "#{candidate_name}#{suffix}"
        return candidate_name_with_suffix unless name_taken?(candidate_name_with_suffix) || name_taken?(candidate_name)

        counter += 1
      end
    end

    # Checks if a name is already taken
    # @param name [String] The name to check
    # @return [Boolean] true if name is taken, false otherwise
    def name_taken?(name)
      existing_field_names.include?(name)
    end
  end
end
