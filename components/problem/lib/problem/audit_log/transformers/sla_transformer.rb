# frozen_string_literal: true
module Problem
  module AuditLog
    module Transformers
      class SlaTransformer
        def t(key, options = {})
          options[:default] = I18n.t("audit_log.sla_policy.#{key}", **options)
          options[:module] = I18n.t('audit_log.sla_policy.module_name.problem')
          I18n.t("audit_log.sla_policy_with_parent_entity.#{key}", **options)
        end

        def customised_label_for_priority
          I18n.t('problem_fields.fields.priority')
        end

        def get_priority_name(priority)
          Itil::ProblemConstants.translate_priority_name(priority)
        end

        def get_translation_keys
          {}
        end

        def get_custom_field(key)
          col = key.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX) ? :column_name : :name
          current_tenant.problem_fields_from_cache.detect { |x| x.safe_send(col) == key }
        end

        def get_nested_field(key)
          current_tenant.problem_nested_fields_from_cache.map(&:nested_fields).flatten.detect { |x| x.name == key }
        end

        def object_type
          'problem_sla_policy'.freeze
        end

        private

        def current_tenant
          @_current_tenant ||= Workspace.current
        end
      end
    end
  end
end
