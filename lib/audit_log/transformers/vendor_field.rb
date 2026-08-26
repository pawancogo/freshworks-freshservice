# frozen_string_literal: true
module AuditLog
  module Transformers
    class VendorField < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        label = @properties[:label]
        @name = label unless label.nil?
        @module_name = I18n.t("js_translations.audit_logs.transformer.object_type.msp_itil_vendorformfield") if ::Account.current.msp_enabled?
      end

      def humanize_create(humanized_changes)
        super
        required = @properties[:required]
        return if required.nil?
        required_val = required ? I18n.t("audit_log.jolt_common.label.itil_vendorformfield.field_required") : I18n.t("audit_log.jolt_common.label.itil_vendorformfield.field_not_required")
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: '', attribute_val: required_val}) )
      end

      private

      def handle_label_attribute
        translation_key = "audit_log.jolt_common.module.itil_vendorformfield.label.label"
        I18n.exists?(translation_key) ? I18n.t(translation_key) : 'Label'
      end
    end
  end
end
