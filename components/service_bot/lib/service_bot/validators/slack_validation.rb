# frozen_string_literal: true
module ServiceBot
  module Validators
    class SlackValidation < ApiValidation
      MAX_TESTING_GROUP_USERS = 20
      attr_accessor :ticket_status_change, :ticket_reply, :sr_approval, :change_approval, :mandate_business_rules, :auto_incident_creation, :virtual_agent, :collaboration, :opt_for_advance_va, :testing_mode, :testing_group

      validates :ticket_status_change, data_type:{ rules: 'Boolean' }
      validates :ticket_reply, data_type:{ rules: 'Boolean' }
      validates :sr_approval, data_type:{ rules: 'Boolean'}
      validates :change_approval, data_type:{ rules: 'Boolean' }
      validates :mandate_business_rules, data_type:{ rules: 'Boolean' }
      validates :auto_incident_creation, data_type:{ rules: 'Boolean' }
      validates :virtual_agent, data_type:{ rules: 'Boolean' }
      validates :testing_mode, data_type:{ rules: 'Boolean' }
      validates :opt_for_advance_va, data_type:{ rules: 'Boolean' }
      validates :collaboration, data_type: { rules: Hash },
      hash: {
        enabled: { data_type: {rules: 'Boolean'} }
      }
      validates :testing_group, data_type: { rules: Hash }, hash: {
        users: { data_type: { rules: Array } }
      }
      validate :validate_testing_group_users_limit

      def validate_testing_group_users_limit
        return if testing_group.blank? || !testing_group['users'].is_a?(Array)
        users_count = testing_group[:users].size
        return if users_count.positive? && users_count <= MAX_TESTING_GROUP_USERS
        errors.add(:testing_group_users, :test_group_users_out_of_bound)
      end
    end
  end
end
