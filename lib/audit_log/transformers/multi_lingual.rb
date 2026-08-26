# frozen_string_literal: true
module AuditLog
  module Transformers
    class MultiLingual < AuditLog::Transformers::Base
      MODULE_NAME = {
        "service_catalog" => "Service Catalog"
      }

      def initialize(entry, options = {})
        super
        @properties = @entry[:content][:properties] || {}
        @language = @properties[:language]
        @module_type = @properties[:module_type]
      end

      def transform_description
        humanize_state_changes
      end

      def humanize_state_changes
        humanized_changes = []
        action = @action.to_sym
        if action == TransformerConstants::ACTION_CREATE || action == TransformerConstants::ACTION_UPDATE
          humanize_create_or_update(humanized_changes)
        elsif action == TransformerConstants::ACTION_DESTROY
          humanize_destroy(humanized_changes)
        end
        humanized_changes
      end

      private

      attr_reader :language, :module_type, :properties

      def humanize_create_or_update(humanized_changes)
        humanized_changes << I18n.t('audit_log.multi_lingual.upload',  module_name: MODULE_NAME[module_type])
        humanized_changes << language
      end

      def humanize_destroy(humanized_changes)
        humanized_changes << I18n.t('audit_log.multi_lingual.destroy',  module_name: MODULE_NAME[module_type])
        humanized_changes << language
      end

      def object_name(properties)
        I18n.t('audit_log.multi_lingual.translation')
      end
    end
  end
end
