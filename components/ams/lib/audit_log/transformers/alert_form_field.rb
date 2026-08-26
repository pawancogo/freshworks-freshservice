# frozen_string_literal: true
module AuditLog
  module Transformers
    class AlertFormField < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        label = @properties[:label]
        @name = label unless label.nil?
      end

      def humanize_create(humanized_changes)
        super
        field_options = @properties[:field_options]
        persist_raw = field_options[:persist] if field_options.is_a?(Hash)
        return if persist_raw.nil? # If persist is not present, return early

        # Use custom message for auto update based on persist value
        # When persist is true, auto-update is NOT enabled
        status = (persist_raw == 'true') ? NOT_ENABLED : ENABLED
        message = "#{AUTO_UPDATE_ALERT_PREFIX} #{status}"
        humanized_changes << Array.wrap(message)
      end

      def humanize_update(humanized_changes, changes)
        persist_changes = changes.delete(:persist) # Capture and remove persist changes before parent handles it
        super
        return if persist_changes.blank?

        # Use custom message for auto update based on persist change
        # When persist is true, auto-update is turned off
        _, new_val = persist_changes
        status = new_val ? TURNED_OFF : ENABLED
        message = "#{AUTO_UPDATE_ALERT_PREFIX} #{status}"
        humanized_changes << Array.wrap(message)
      end

      private

      def audit_object_id
        @entry.dig(:content, :properties, :workspace_display_id)
      end
    end
  end
end
