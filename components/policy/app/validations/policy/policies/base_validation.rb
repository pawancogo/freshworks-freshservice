# frozen_string_literal: true

module Policy
  module Policies
    class BaseValidation < ApiValidation
      attr_accessor :name, :description, :module_type, :active, :is_default,
                    :condition_data, :action_data

      HASH_PARAMS = %w[condition_data action_data escalations].freeze

      validates :name, presence: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
      validates :description, allow_nil: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT, message: :too_long }
      validates :module_type, presence: true
      validates :active, inclusion: { in: [true, false], message: 'must be true or false' }, allow_nil: true
      validates :is_default, inclusion: { in: [true, false], message: 'must be true or false' }, allow_nil: true
      validates :condition_data, presence: true
      validates :action_data, presence: true

      validate :validate_condition_data_type
      validate :validate_action_data_type

      def initialize(request_params, item = nil, allow_string_param = false)
        self.skip_hash_params_for_parameters = HASH_PARAMS
        super
      end

      private

      def validate_condition_data_type
        return if condition_data.blank?

        errors.add(:condition_data, 'must be a hash') unless condition_data.is_a?(Hash)
      end

      def validate_action_data_type
        return if action_data.blank?

        errors.add(:action_data, 'must be a hash') unless action_data.is_a?(Hash)
      end
    end
  end
end
