# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      class ConditionEvaluator
        USER_LIST = %(current_user).freeze
        def initialize(user_details:, condition_data:)
          @user_details = user_details
          @condition_data = condition_data
        end

        def handle_restricted_user_fields
          user_interface = Users::Services::PublicInterface.new
          user_fields = user_interface.all_contact_fields_as_hash
          current_user_custom_field_data = user_interface.custom_field_data
          @condition_data.each do |condition|
            contact_field = user_fields.find { |field| field[:name] == condition['name'] }
            next if contact_field.blank? || !USER_LIST.include?(condition['evaluate_on']) || @user_details.key?(condition['name'])
            cond = Va::HashBasedConditionEvaluator.new(condition)
            condition[:satisfied] = cond.matches(current_user_custom_field_data)
          end
        end
      end
    end
  end
end
