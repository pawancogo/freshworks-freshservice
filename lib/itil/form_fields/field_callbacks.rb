# frozen_string_literal: true
module Itil
  module FormFields
    module FieldCallbacks
      extend ActiveSupport::Concern
      included do
        before_save :sanitize_attributes
        before_save :validate_name, if: -> { formserv_writes_enabled? && new_field? }
        before_save :validate_planning_field, if: -> { formserv_writes_enabled? && wlm_field? }
        before_validation :strip_label, if: :formserv_writes_enabled?

        def wlm_field?
          'planned_effort'
        end

        private

        def validate_name
          current_fields = Set.new(_parent_form.flat_fields.map { |field| "#{field.name}_#{field.form_id}_#{field.workspace_id}" })
          errors.add(:name, 'Field with the given name already exists') if current_fields.include?("#{name}_#{form_id}_#{workspace_id}")
        end

        def validate_planning_field
          return if (workload_config_enabled? && (visible == true)) || (!workload_config_enabled? && (visible == false))

          errors.add(:base, I18n.t('ticket_fields.workload_field_sync_error'))
        end

        def workload_config_enabled?
          @workload_config_enabled ||= begin
            if Account.current.get_wlm_config[:enabled]
              true
            else
              wlm_config = Account.current.configs.find_by(config_type: ::Config::TYPES[:workload_management]).try(:config)
              wlm_config && wlm_config[:enabled]
            end
          end
        end

        def strip_label
          # rubocop:disable Cop/CopDisableFinder, Style/RedundantSelf
          self.label = self.label.strip if self.label.present?
          self.label_in_portal = self.label_in_portal.strip if self.respond_to?(:label_in_portal) && self.label_in_portal.present?
          # rubocop:enable Cop/CopDisableFinder, Style/RedundantSelf
        end

        def formserv_writes_enabled?
          config = Account.current.formserv_module_configuration_from_cache(ar_module_type)
          config.try(:write_mode_formserv?) || false
        end

        def sanitize_attributes
          attrs_to_sanitize = attributes_to_sanitize

          attrs_to_sanitize.each do |sanitize_attr|
            current_val = safe_send(sanitize_attr)
            safe_send("#{sanitize_attr}=", RailsFullSanitizer.sanitize(current_val))
          end
        end

        def attributes_to_sanitize
          []
        end

        def new_field?
          id.blank? || _parent_form.create_field?({ id: id })
        end

        def ar_module_type
          raise 'ar_module_type is not defined in subclasses'
        end
      end
    end
  end
end
