# frozen_string_literal: true

module AuditLog
  module Transformers
    # Transforms audit log entries for checklist template mappings into human-readable descriptions.
    # Handles create (link) and destroy (unlink) actions.
    class ChecklistTemplateMapping < AuditLog::Transformers::Base
      def initialize(entry, options = {})
        super(entry, options)
      end

      def transform_description
        transform_mapping
      end

      def transform
        data = super
        return data unless data

        data[:object_id] = extract_associations.dig(:checklist_template, :id)
        data[:object_name] = extract_associations.dig(:checklist_template, :name)
        data[:action] = I18n.t('admin.audit_log.action.update') # We have only update action for Link/Unlink
        data[:object_type] = 'checklist_template'
        data[:color_flag] = 'update'
        data
      end

      private

      # Translation helper method
      # Uses checklist_template translations since mappings use link/unlink
      # @param key [String] the translation key (without the base path)
      # @param options [Hash] interpolation options for the translation
      # @return [String] the translated text
      def t(key, options = {})
        I18n.t("audit_log.checklist_template.description.#{key}", **options)
      end

      # Main transformation method that routes to appropriate handler based on action type
      # Mapping create = link, Mapping destroy = unlink
      # @return [Array<String>] array of humanized change descriptions
      def transform_mapping
        properties = extract_properties
        changes = extract_changes
        humanized_changes = []

        case @action.to_sym
        when :create
          # Mapping create = link
          humanized_changes.concat(handle_link(changes, properties))
        when :destroy
          # Mapping destroy = unlink
          humanized_changes.concat(handle_unlink(changes, properties))
        end

        humanized_changes.compact
      end

      # Extract properties from the audit log entry
      # @return [Hash] the properties hash
      def extract_properties
        @entry[:content][:properties] || {}
      end

      # Extract changes from the audit log entry
      # @return [Hash] the changes hash
      def extract_changes
        @entry[:content][:changes] || {}
      end

      # Extract associations from the audit log entry
      # @return [Hash] the associations hash
      def extract_associations
        @entry[:content][:associations] || {}
      end

      # Handles link action (linking a service item to a checklist template)
      # @param changes [Hash] the changes from the audit log entry
      # @param properties [Hash] the properties from the audit log entry
      # @return [Array<String>] array containing the link message
      def handle_link(changes, properties)
        checklist_name = extract_checklist_name(changes, properties)
        item_name = extract_item_name(changes, properties)
        return [] if checklist_name.blank? || item_name.blank?

        [t("link", {
          item_name: item_name,
          checklist_name: checklist_name
        })]
      end

      # Handles unlink action (unlinking a service item from a checklist template)
      # @param changes [Hash] the changes from the audit log entry
      # @param properties [Hash] the properties from the audit log entry
      # @return [Array<String>] array containing the unlink message
      def handle_unlink(changes, properties)
        checklist_name = extract_checklist_name(changes, properties)
        item_name = extract_item_name(changes, properties)
        return [] if checklist_name.blank? || item_name.blank?

        [t("unlink", {
          item_name: item_name,
          checklist_name: checklist_name
        })]
      end

      # Extracts checklist name from associations, changes, or properties
      # For mapping entries, extracts from associations.checklist_template.name
      # @param changes [Hash] the changes hash
      # @param properties [Hash] the properties hash
      # @return [String, nil] the checklist name
      def extract_checklist_name(changes, properties)
        # First try associations (primary source for mapping entries)
        associations = extract_associations
        associations.dig(:checklist_template, :name)
      end

      # Extracts item name from associations, changes, or properties
      # For mapping entries, extracts from associations.checklistable.name
      # Tries multiple possible keys to find the item name
      # @param changes [Hash] the changes hash
      # @param properties [Hash] the properties hash
      # @return [String, nil] the item name
      def extract_item_name(changes, properties)
        # First try associations (primary source for mapping entries)
        associations = extract_associations
        associations.dig(:checklistable, :name)
      end
    end
  end
end
