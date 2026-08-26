# frozen_string_literal: true
require 'set'

module WorkflowNodes
  module Subflow
    class MappingsValidator < ApiValidation
      include Admin::WorkflowsHelper

      attr_reader :data, :max_keys
      validate :validate_data

      def initialize(data)
        @data = data
        @max_keys = get_max_keys.to_i
      end

      # rubocop:disable all
      def validate_data
        return if data.nil? || data[:mappings].nil?
        errors.add(:mappings, "Mappings must contain only #{max_keys} keys") and return if data[:mappings].length > max_keys
        seen_keys = Set.new
        data[:mappings].each do |mapping|
          key = mapping[:key]
          value = mapping[:value]
          errors.add(:mappings, "Key #{key} must be a String") if key.nil? || !key.is_a?(String) || key.empty?
          errors.add(:mappings, "Value for key #{key} must be a string or hash") if (value.nil? || (!value.is_a?(String) && !value.is_a?(Hash)))
          # Check for duplicate keys (only for valid string keys)
          valid_key?(seen_keys, key)
        end
      end
      # rubocop:enable all

      def valid_key?(seen_keys, key)
        return unless key.is_a?(String) && !key.empty?
        if seen_keys.include?(key)
          errors.add(:mappings, "Key #{key} must be unique")
        else
          seen_keys.add(key)
        end
      end
    end
  end
end
