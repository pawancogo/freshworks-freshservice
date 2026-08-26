# frozen_string_literal: true
module ItilWebhook
  class WebhookDelegator < BaseDelegator
    include ItilWebhook::Constants
    PCR_PAYLOAD_VALUES = %w(problem_create problem_update change_create change_update).freeze
    PCR_SUB_PAYLOAD_VALUES = %w(problem change).freeze
    private_constant :PCR_PAYLOAD_VALUES, :PCR_SUB_PAYLOAD_VALUES

    validate :check_limit
    validate :check_current_account_access

    def check_limit
      return if Workspace.current.webhooks.visible.count < MAX_SUBSCRIPTIONS_PER_MODULE
      errors.add(:webhooks, message: :webhook_maximum_limit_reached,
                 limit: MAX_SUBSCRIPTIONS_PER_MODULE)
    end

    def check_current_account_access
      is_itil_payload = PCR_PAYLOAD_VALUES.include?(payload_type)
      is_itil_sub_payload = PCR_SUB_PAYLOAD_VALUES.include?(payload_subtype)
      errors.add(:require_feature, :itil_modules) if (is_itil_payload || is_itil_sub_payload) && !Account.current.features.itil_modules?
    end
  end
end
