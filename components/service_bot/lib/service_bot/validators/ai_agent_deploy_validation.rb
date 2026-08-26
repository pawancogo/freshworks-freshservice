# frozen_string_literal: true

module ServiceBot
  module Validators
    class AiAgentDeployValidation < ApiValidation
      MAX_TESTING_GROUP_USERS = 20
      VALID_CHANNELS = ::AiAgentChannelMapping.channels.keys.freeze
      VALID_AGENT_STATUSES = %w[draft active].freeze

      attr_accessor :channel, :channel_instance_id, :testing_mode, :testing_group, :agent_status

      validates :channel, custom_inclusion: { in: VALID_CHANNELS }, allow_nil: true
      validates :channel_instance_id, data_type: { rules: String }, allow_nil: true
      validates :testing_mode, data_type: { rules: 'Boolean' }, allow_nil: true
      validates :agent_status, custom_inclusion: { in: VALID_AGENT_STATUSES }, allow_nil: true
      validates :testing_group, data_type: { rules: Hash }, allow_nil: true

      validate :validate_testing_group_structure, :validate_testing_group_users_limit, :validate_testing_mode_requires_users

      private

      def validate_testing_group_structure
        return if testing_group.blank?

        users = testing_group[:users]
        return if users.nil?

        unless users.is_a?(Array)
          errors.add(:testing_group, 'users must be an array')
          return
        end

        return if users.all? { |u| u.is_a?(Integer) }

        errors.add(:testing_group, 'users must contain only integer IDs')
      end

      def validate_testing_group_users_limit
        return if testing_group.blank?

        users = testing_group[:users]
        return unless users.is_a?(Array)

        if users.empty? && testing_mode == true
          errors.add(:testing_group, 'users cannot be empty when testing_mode is enabled')
          return
        end

        return if users.size <= MAX_TESTING_GROUP_USERS

        errors.add(:testing_group, "users cannot exceed #{MAX_TESTING_GROUP_USERS} members")
      end

      def validate_testing_mode_requires_users
        return unless testing_mode == true
        return if testing_group.present? && testing_group[:users].present?

        errors.add(:testing_group, 'is required when testing_mode is true')
      end
    end
  end
end
