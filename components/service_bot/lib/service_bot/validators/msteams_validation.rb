# frozen_string_literal: true
module ServiceBot
  module Validators
    class MsteamsValidation < ApiValidation
      MAX_TESTING_GROUP_USERS = 20
      attr_accessor :agent_updated, :reply_added, :note_added, :status_or_priority_changed, :group_updated, :service_request, :agent_change_approval,
        :requester_ticket_reply_added, :requester_ticket_resolved, :requester_service_request_approval, :requester_change_approval, :ml_suggestions,
        :mandate_business_rules, :existing_whitelist_groups, :new_whitelist_groups, :opt_for_advance_va, :testing_mode, :testing_group

      validates :agent_updated, data_type:{ rules: 'Boolean' }
      validates :reply_added, data_type:{ rules: 'Boolean' }
      validates :note_added, data_type:{ rules: 'Boolean' }
      validates :status_or_priority_changed, data_type:{ rules: 'Boolean'}
      validates :group_updated, data_type:{ rules: 'Boolean' }
      validates :service_request, data_type:{ rules: 'Boolean'}
      validates :agent_change_approval, data_type:{ rules: 'Boolean'}
      validates :requester_ticket_reply_added, data_type:{ rules: 'Boolean'}
      validates :requester_ticket_resolved, data_type:{ rules: 'Boolean' }
      validates :requester_service_request_approval, data_type:{ rules: 'Boolean' }
      validates :requester_change_approval, data_type:{ rules: 'Boolean' }
      validates :ml_suggestions, data_type:{ rules: 'Boolean' }
      validates :mandate_business_rules, data_type:{ rules: 'Boolean' }
      validates :existing_whitelist_groups, data_type: { rules: Array }
      validates :new_whitelist_groups, data_type: { rules: Array }
      validate :msteams_app_installed
      validates :opt_for_advance_va, data_type:{ rules: 'Boolean' }
      validates :testing_mode, data_type: { rules: 'Boolean' }
      validates :testing_group, data_type: { rules: Hash }, hash: {
        users: { data_type: { rules: Array } }
      }
      validate :validate_testing_group_users_limit

      def msteams_app_installed
        return if installed_app.present?
        errors.add(:msteams_app_not_found, message: I18n.t("integrations.#{Integrations::Constants::APP_NAMES[:msteams]}.message.no_app_found"))
      end

      def installed_app
        Account.current.installed_app_data(Integrations::Constants::APP_NAMES[:msteams])
      end

      def validate_testing_group_users_limit
        return if testing_group.blank? || !testing_group['users'].is_a?(Array)
        users_count = testing_group[:users].size
        return if users_count.positive? && users_count <= MAX_TESTING_GROUP_USERS
        errors.add(:testing_group_users, :test_group_users_out_of_bound)
      end
    end
  end
end
