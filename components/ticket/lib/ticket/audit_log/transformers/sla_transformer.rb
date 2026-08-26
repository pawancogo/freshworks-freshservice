# frozen_string_literal: true
module Ticket
  module AuditLog
    module Transformers
      class SlaTransformer
        def t(key, options = {})
          options[:default] = I18n.t("audit_log.sla_policy.#{key}", **options)
          options[:module] = I18n.t("audit_log.sla_policy.module_name.ticket")
          I18n.t("audit_log.sla_policy_with_parent_entity.#{key}", **options)
        end

        def customised_label_for_priority
          @customised_label_for_priority ||= Helpdesk::TicketField.customised_labels_for_default_fields[:priority]
        end

        def get_priority_name(priority)
          TicketConstants.translate_priority_name(priority)
        end

        def get_translation_keys
          {}
        end

        def get_custom_field(key)
          col = (key.starts_with?(Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]) || key.starts_with?(Import::CustomField::LF_VIR_COL_PREFIX)) ? :prefered_ff_col : :name
          account.ticket_fields_from_cache.detect { |x| x.safe_send(col) == key }
        end

        def get_nested_field(key)
          account.nested_fields_from_cache.map(&:nested_ticket_fields).flatten.detect { |x| x.name == key }
        end

        def object_type
          'ticket_sla_policy'.freeze
        end

        private

        def account
          @account ||= ::Account.current
        end
      end
    end
  end
end
