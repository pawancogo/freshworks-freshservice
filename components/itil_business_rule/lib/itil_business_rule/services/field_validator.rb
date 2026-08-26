# frozen_string_literal: true
module ItilBusinessRule
  module Services
    class FieldValidator
      def restricted_field_present?(condition)
        return false unless ItilBusinessRule::Constants::USERS_META_FIELDS.include?(condition['evaluate_on'])

        restricted_fields = Users::Services::PublicInterface.new.restricted_user_fields.map(&:name)
        restricted_fields.include?(condition['name'])
      end
    end
  end
end
