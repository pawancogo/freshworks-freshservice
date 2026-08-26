# frozen_string_literal: true
module Change
  module AuditLog
    module Transformers
      class SlaTransformer
        def t(key, options = {})
          options[:default] = I18n.t("audit_log.sla_policy.#{key}", **options)
          options[:module] = I18n.t("audit_log.sla_policy.module_name.change")
          I18n.t("audit_log.sla_policy_with_parent_entity.#{key}", **options)
        end

        def customised_label_for_priority
          @customised_label_for_priority ||= Itil::ChangeField.change_fields_custom_labels[:priority]
        end

        def get_priority_name(priority)
          Itil::ChangeConstants.translate_priority_name(priority)
        end

        def get_translation_keys
          {}.tap do |tr|
            tr[:change_type] = I18n.t("change_fields.fields.change_type")
          end
        end

        def get_custom_field(key)
          col = (key.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX) || key.starts_with?(Itil::ChangeField::MSCF_COL_PREFIX) || key.starts_with?(Itil::ChangeField::LF_VIR_COL_PREFIX)) ? :prefered_ff_col : :name
          account.change_fields_from_cache.detect { |x| x.safe_send(col) == key }
        end

        def get_nested_field(key)
          account.change_nested_fields_from_cache.map(&:nested_fields).flatten.detect { |x| x.name == key }
        end

        def object_type
          'change_sla_policy'.freeze
        end

        private

        def account
          @account ||= ::Account.current
        end
      end
    end
  end
end
