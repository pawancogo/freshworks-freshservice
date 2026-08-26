# frozen_string_literal: true
require 'set'

module SubflowDef
  class Validator < ApiValidation
    include Admin::WorkflowsHelper

    attr_reader :input_data, :output_data, :max_keys
    validate :validate_input_data
    validate :validate_output_data

    def initialize(input_data, output_data)
      @input_data = input_data
      @output_data = output_data
      @max_keys = get_max_keys.to_i
    end

    # rubocop:disable all
    def validate_input_data
      return if input_data.nil?

      errors.add(:input_data, "Input data must contain at most #{max_keys} keys") and return if input_data.length > max_keys

      seen_keys = Set.new
      input_data.each do |data|
        key = data[:key]
        type = data[:type]
        errors.add(:input_data, "Invalid type for key #{key}") if type.nil? || !type.is_a?(Numeric) || !valid_type?(type)
        errors.add(:input_data, "Key #{key} must be a String") if key.nil? || !key.is_a?(String) || key.empty?
        errors.add(:input_data, "Invalid value - #{key} must be a valid FS object") if (type == Workflow::SubflowDef::DATA_TYPES[:fs_object] && !valid_fs_object?(data))
        # Check for duplicate keys (only for valid string keys)
        valid_key?(seen_keys, key, :input_data)
      end
    end

    def validate_output_data
      return if output_data.nil?
      errors.add(:output_data, "Output data must contain at most #{max_keys} keys") and return if output_data.length > max_keys
      seen_keys = Set.new
      output_data.each do |data|
        key = data[:key]
        type = data[:type]
        value = data[:value]
        errors.add(:output_data, "Invalid type for key #{key}") if type.nil? || !type.is_a?(Numeric) || !valid_type?(type)
        errors.add(:output_data, "Key #{key} must be a String") if key.nil? || !key.is_a?(String) || key.empty?
        errors.add(:output_data, "Invalid value - #{key} must be a valid FS object") if (type == Workflow::SubflowDef::DATA_TYPES[:fs_object] && (value.nil? || !value.is_a?(Hash) || value.empty?))
        errors.add(:output_data, "Value for key #{key} must be a string") if (type != Workflow::SubflowDef::DATA_TYPES[:fs_object] && (value.nil? || !value.is_a?(String) || value.empty?))
        # Check for duplicate keys (only for valid string keys)
        valid_key?(seen_keys, key, :output_data)
      end
    end
    # rubocop:enable all

    private

    def valid_fs_object?(data)
      data = data.with_indifferent_access
      data.dig(:fs_object).present? && data.dig(:fs_object, :name).present?
    end

    def valid_type?(type)
      Workflow::SubflowDef::DATA_TYPES.invert.key?(type)
    end

    def valid_key?(seen_keys, key, type)
      return unless key.is_a?(String) && !key.empty?
      if seen_keys.include?(key)
        errors.add(type, "Key #{key} must be unique")
      else
        seen_keys.add(key)
      end
    end
  end
end
