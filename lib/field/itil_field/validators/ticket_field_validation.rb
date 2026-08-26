# frozen_string_literal: true

module Field
  module ItilField
    module Validators
      # Ticket Form Field validator implementation
      # Implements ticket-specific field validation logic with enhanced checks
      class TicketFieldValidation
        # Main validation method for ticket fields
        def validate(field, field_info, field_details = {}, unique_label: false)
          validate_duplicate_name(field, field_info)
          validate_custom_object(field, field_details)
          return field.errors.empty? unless unique_label

          validate_duplicate_label(field, field_info)
          validate_duplicate_requester_label(field, field_info)

          field.errors.empty?
        end

        def validate_duplicate_label(field, field_info, field_label = nil)
          # on field creation, field is passed from which label can be taken but on field updation, this method is directly
          # called and new label will be present in params and not the field object
          field_label ||= field.label
          return unless field_info[:labels].include?(field_label.strip.downcase)

          field.errors.add(:label, "#{field_label} : #{I18n.t('common_activities.custom_field_error')}")
        end

        def validate_duplicate_requester_label(field, field_info, field_label_in_portal = nil)
          return if field.label_in_portal.blank?

          field_label_in_portal ||= field.label_in_portal
          return unless field_info[:requester_labels].include?(field_label_in_portal.strip.downcase)

          field.errors.add(:label, "#{field_label_in_portal} : #{I18n.t('common_activities.custom_field_error')}")
        end

        private

        def validate_duplicate_name(field, field_info)
          return unless field_info[:names].include?(field.name)

          field.errors.add(:base, I18n.t('common_activities.custom_field_error'))
        end

        def validate_custom_object(field, field_details)
          return unless should_validate_custom_object?(field_details)

          return unless invalid_custom_object?(field_details)

          field.errors.add(:base, I18n.t('common_activities.invalid_custom_object'))
        end

        def should_validate_custom_object?(field_details)
          Account.current.old_sandbox? &&
          Account.current.ticket_custom_lookup? &&
          Import::CustomField::LOOKUP_TYPES.include?(field_details[:field_type])
        end

        def invalid_custom_object?(field_details)
          return false unless field_details[:field_options]&.dig('data_source')&.starts_with?('bo_') # if it is a standard object

          Workspace.current.global_workspace?
        end
      end
    end
  end
end
