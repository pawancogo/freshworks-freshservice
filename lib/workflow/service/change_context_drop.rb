# frozen_string_literal: true

module Workflow
  module Service
    class ChangeContextDrop < ItilContextDrop
      def priority
        Itil::ChangeConstants.translate_priority_name(@source.priority)
      end

      def impact
        Itil::ChangeConstants.impact_name(@source.impact)
      end

      def risk
        Itil::ChangeConstants.risk_name(@source.risk)
      end

      def change_type
        Itil::ChangeTypeUtils.change_type_name(@source.change_type)
      end

      private

      def multiselect_fields?(method)
        (method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']) || method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_lookup'])) && (method.ends_with?('_id') || method.ends_with?('_email'))
      end

      def module_name
        "change"
      end
    end
  end
end
