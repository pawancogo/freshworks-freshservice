# frozen_string_literal: true

module AuditLog
  module Transformers
    class EsignSettings < AuditLog::Transformers::ModuleTransformer
      def initialize(entry, options = {})
        super
        @module_name = I18n.t('audit_log.document_template.esign_settings.title')
      end

      def humanize_update(humanized_changes, changes)
        changes.each do |key, change|
          next unless key.eql?(:config)
          _, new_change = change
          humanized_changes << I18n.t('audit_log.document_template.esign_settings.default_provider_update') if new_change[:esign_app_id].present?
        end
      end

      def object_type(content)
        'esign_settings'
      end

      def object_name(properties)
        'E-sign Provider'
      end
    end
  end
end
