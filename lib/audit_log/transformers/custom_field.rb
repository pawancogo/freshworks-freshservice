# frozen_string_literal: true
module AuditLog
  module Transformers
    class CustomField < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @name = @properties[:label]
      end

      def humanize_create(humanized_changes)
        super
        required = @properties[:required]
        return if required.nil?
        required_val = if required
          field_requirement_translation('field_required', {})
        else
          field_requirement_translation('field_not_required', {})
        end
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: '', attribute_val: required_val}) )
      end

      private

      def field_requirement_translation(key, options)
        translation_key = "audit_log.jolt_common.label.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key, **options) : key
      end
    end
  end
end
