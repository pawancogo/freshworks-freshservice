# frozen_string_literal: true

module ItilBusinessRuleCore
  class ControllerUtil
    class << self
      def unmandated_fields(field_states: {}, field_mappings: {})
        return [] if field_states.blank?
        field_list = []
        field_states.each do |field_name, field_hash|
          if field_hash[:mandatory] == false
            mapped_name = field_mappings.fetch(field_name.to_sym, field_name).to_s
            field_list << mapped_name
          end
        end
        field_list
      end

      def populate_br_errors(errors, private_api = true)
        private_api ? populate_private_api_br_errors(errors) : populate_public_api_br_errors(errors)
      end

      private

      def populate_private_api_br_errors(errors)
        error_hash = { errors: [message: ErrorConstants::ERROR_MESSAGES[:violated_business_rules], description: {}, code: 'violated_business_rules'], status: :bad_request }
        error_hash[:errors][0][:field] = 'business_rules'
        errors.each do |error|
          error_type = error[:error_type]
          field_display_name = error[:field_display_name]
          if error_type == :validation || error[:disabled_br_action]
            error_hash[:errors][0][:description][:custom_validation] = field_display_name
          else
            error_hash[:errors][0][:description]["field_is_#{error_type}".to_sym] = field_display_name
          end
        end
        error_hash
      end

      def populate_public_api_br_errors(errors)
        error_obj = ActiveModel::Errors.new(Object.new)
        errors.each do |error|
          error_type = error[:error_type]
          if error_type == :validation || error[:disabled_br_action]
            error_obj.add(:business_rules, message: error[:field_label] || error[:field_display_name])
          else
            field_label = error[:field_label]
            error_obj.add(:business_rules, message: I18n.t("js_translations.business_rules.error_messages.field_is_#{error_type}", label: field_label))
          end
        end
        { errors: error_obj, status: :bad_request }
      end
    end
  end
end
