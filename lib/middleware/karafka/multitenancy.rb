# frozen_string_literal: true

module Middleware
  module Karafka
    # Middleware for handling multitenancy in Karafka consumers
    class Multitenancy
      def initialize(message)
        @message = message
        @account_id = message.payload.dig('data', 'account_id')
      end

      # Calls the Multitenancy middleware and sets the current account ID.
      # Returns if the payload type is not of Freshservice service type
      # Returns if the account ID is blank (for freshservice payloads).
      def call
        # AI Agent events handle their own multitenancy via tenant_accounts in payload. - pass through
        return yield if block_given? && ai_agent_payload?

        return if !valid_stack? || !sent_from_fs? || @account_id.blank? || !allowed_payload_type?

        Sharding.select_shard_of(@account_id) do
          account = Account.find_by(id: @account_id.to_s)
          return unless account

          account.make_current
          ActsAsTenant.current_tenant = account
          yield if block_given?
        end
      end

      private

      attr_reader :message, :account_id

      def sent_from_fs?
        service = message.payload.dig('data', 'service')
        service && service.start_with?('freshservice', 'freddy')
      end

      def allowed_payload_type?
        payload_type = message.payload.dig('data', 'payload_type')
        allowed_payload_type_methods.any? { |method| send(method, payload_type) }
      end

      def allowed_payload_type_methods
        [
          :allowed_approval_payload?,
          :allowed_survey_payload?,
          :allowed_timesheet_payload?,
          :allowed_task_management_payload?,
          :allowed_skill_payload?,
          :allowed_itam_payload?,
          :allowed_freddy_copilot_payload?
        ]
      end

      def allowed_approval_payload?(payload_type)
        ::Karafka::Approval::Constants::ALL_APPROVAL_PAYLOAD_TYPES.include?(payload_type) && relevant_payload?
      end

      def allowed_itam_payload?(payload_type)
        Itam::Constants::ITAM_PAYLOAD_TYPES.include?(payload_type)
      end

      def allowed_survey_payload?(payload_type)
        ::Csat::Constants::SURVEY_PAYLOAD_TYPES.include?(payload_type)
      end

      def allowed_timesheet_payload?(payload_type)
        ::TimeTracking::Constants::TimeEntry::WHITELISTED_PAYLOAD_TYPES.include?(payload_type)
      end

      def allowed_skill_payload?(payload_type)
        ::SkillCore::Constants::SKILL_PAYLOAD_TYPES.include?(payload_type)
      end

      def ai_agent_payload?
        message.payload.dig('data', 'service') == 'ai-apps' &&
          message.payload.dig('data', 'payload', 'anchor_product') == 'freshservice'
      end

      def allowed_freddy_copilot_payload?(payload_type)
        ::Freddy::CopilotConstants::EVENT_PAYLOAD_TYPES.include?(payload_type)
      end

      def allowed_task_management_payload?(payload_type)
        ::Karafka::TaskManagement::Constants::CHECKLIST_PAYLOAD_TYPES.include?(payload_type)
      end

      def relevant_payload?
        !message.payload.dig('data', 'payload', 'event_info', 'service').eql?('fs-itildesk') &&
          (Itil::Approval::ITIL_APPROVABLES.include?(message.payload.dig('data', 'payload', 'model_properties', 'approvable_type')) || approval_set_payload?)
      end

      def approval_set_payload?
        ::Karafka::Approval::Constants::APPROVAL_SET_PAYLOAD_TYPES.include?(message.payload.dig('data', 'payload_type'))
      end

      def valid_stack?
        return true if !Rails.env.staging?
        regex = KARAFKA_CONSUMER_CONFIG[:stack_regex]
        return false if regex.blank?
        full_domain = message.payload.dig("data", "payload", "account_full_domain")
        return !!(full_domain =~ Regexp.new(regex)) if full_domain.present?
        validate_using_account_id_regex(message)
      end

      def validate_using_account_id_regex(message)
        account_id = message.payload.dig("data", "account_id")
        account_id_regex = BaseRedis.get_key('karafka_account_id_regex') # ^(?:10[0-9]{7}|110000000|20[0-9]{8}|2100000000)$ regex for prestaging
        return false if account_id.blank? || account_id_regex.blank?
        !!(account_id.to_s =~ Regexp.new(account_id_regex))
      end
    end
  end
end
