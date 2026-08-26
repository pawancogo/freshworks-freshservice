# frozen_string_literal: true

require 'cgi'

module Import
  # Helper module for normalizing dropdown values during CSV import validation.
  #
  # This module handles the HTML encoding inconsistency between:
  # - Stored dropdown choices (may be HTML-encoded, e.g., "A&amp;B")
  # - CSV import values (plain text, e.g., "A&B")
  #
  # The normalization ensures consistent comparison by decoding HTML entities
  # from both sides before comparison using CGI.unescapeHTML.
  #
  # Usage:
  #   include Import::DropdownValueNormalizer
  #
  #   # Check if value matches any choice
  #   dropdown_choice_matches?(choices, value)  # => true/false
  #
  module DropdownValueNormalizer
    # Decodes HTML entities from a string for comparison purposes.
    #
    # @param value [String, nil] The value to decode
    # @return [String, nil] The decoded value, or nil if input was nil
    #
    # @example
    #   decode_html_entities("A&amp;B") # => "A&B"
    #   decode_html_entities("&lt;Test&gt;") # => "<Test>"
    def decode_html_entities(value)
      return value unless value.is_a?(String)

      CGI.unescapeHTML(value)
    end

    # Checks if a value matches any of the dropdown choices.
    # Handles HTML encoding differences by normalizing both sides.
    #
    # @param choices [Array<Hash>] Array of choice hashes with 'value' keys
    # @param value [String, nil] The value to check
    # @return [Boolean] true if value matches any choice
    #
    # @example
    #   choices = [{ 'value' => 'A&amp;B' }, { 'value' => 'Option2' }]
    #   dropdown_choice_matches?(choices, 'A&B')  # => true
    #   dropdown_choice_matches?(choices, 'A&amp;B')  # => true
    def dropdown_choice_matches?(choices, value)
      return false if value.blank? || choices.blank?

      normalized_value = decode_html_entities(value)
      choices.any? do |choice|
        normalized_choice = decode_html_entities(choice['value'])
        normalized_choice == normalized_value
      end
    end

    # Finds and returns the first matching choice hash from an array of choices.
    # Useful when you need the full choice object (not just a boolean match).
    #
    # @param choices [Array<Hash>] Array of choice hashes with 'value' keys
    # @param value [String, nil] The value to find
    # @return [Hash, nil] The matching choice hash, or nil
    def find_matching_choice(choices, value)
      return nil if value.blank? || choices.blank?

      normalized_value = decode_html_entities(value)
      choices.find do |choice|
        decode_html_entities(choice['value']) == normalized_value
      end
    end

    # Checks if a value is included in a list of choice values.
    # Handles HTML encoding differences by normalizing both sides.
    #
    # @param choice_values [Array<String>] Array of choice value strings
    # @param value [String, nil] The value to check
    # @return [Boolean] true if value matches any choice value
    #
    # @example
    #   choice_values = ['A&amp;B', 'Option2']
    #   dropdown_value_included?(choice_values, 'A&B')  # => true
    def dropdown_value_included?(choice_values, value)
      return false if value.blank? || choice_values.blank?

      normalized_value = decode_html_entities(value)
      choice_values.any? do |choice_value|
        decode_html_entities(choice_value) == normalized_value
      end
    end

    # Builds a normalized hash for multiselect dropdown validation.
    # Maps decoded choice values to their IDs for lookup.
    #
    # @param choices [Array<Hash>] Array of choice hashes with 'value' and 'id' keys
    # @return [Hash] A hash mapping normalized values to their IDs
    #
    # @example
    #   choices = [{ 'value' => 'A&amp;B', 'id' => 1 }]
    #   build_normalized_choices_hash(choices)  # => { 'A&B' => 1, 'A&amp;B' => 1 }
    def build_normalized_choices_hash(choices)
      return {} if choices.blank?

      choices.each_with_object({}) do |choice, hash|
        choice_value = choice['value']
        choice_id = choice['id']

        # Map both the original and decoded value to the same ID
        hash[choice_value] = choice_id
        decoded_value = decode_html_entities(choice_value)
        hash[decoded_value] = choice_id if decoded_value != choice_value
      end
    end

    # Finds the matching key in a hash using normalized comparison.
    # Useful for nested dropdown choices where hash keys might be HTML-encoded.
    #
    # @param hash [Hash] The hash to search
    # @param lookup_key [String, nil] The key to find
    # @return [String, nil] The actual key in the hash that matches, or nil
    #
    # @example
    #   hash = { 'A&amp;B' => { ... } }
    #   find_normalized_hash_key(hash, 'A&B')  # => 'A&amp;B'
    def find_normalized_hash_key(hash, lookup_key)
      return nil if hash.blank? || lookup_key.blank?

      # First try direct lookup (most common case)
      return lookup_key if hash.key?(lookup_key)

      # Try normalized comparison
      normalized_lookup = decode_html_entities(lookup_key)
      hash.keys.find do |key|
        decode_html_entities(key) == normalized_lookup
      end
    end

    # Gets a value from a hash using normalized key comparison.
    # Returns nil if key not found.
    #
    # @param hash [Hash] The hash to search
    # @param lookup_key [String, nil] The key to find
    # @return [Object, nil] The value associated with the matching key, or nil
    #
    # @example
    #   hash = { 'A&amp;B' => 'value1' }
    #   normalized_hash_fetch(hash, 'A&B')  # => 'value1'
    def normalized_hash_fetch(hash, lookup_key)
      return nil if hash.blank? || lookup_key.blank?

      actual_key = find_normalized_hash_key(hash, lookup_key)
      actual_key ? hash[actual_key] : nil
    end

    # Checks if a value is included in an array of section choices.
    # Handles HTML encoding differences by normalizing both sides.
    #
    # @param section_choices [Array<String>] Array of section choice values
    # @param value [String, nil] The value to check
    # @return [Boolean] true if value matches any section choice
    def section_choice_matches?(section_choices, value)
      return false if value.blank? || section_choices.blank?

      normalized_value = decode_html_entities(value)
      section_choices.any? do |choice|
        decode_html_entities(choice) == normalized_value
      end
    end
  end
end
