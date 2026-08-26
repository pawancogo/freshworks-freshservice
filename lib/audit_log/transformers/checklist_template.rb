# frozen_string_literal: true

module AuditLog
  module Transformers
    # Transforms audit log entries for checklist templates into human-readable descriptions.
    # Handles create, update, and delete actions.
    class ChecklistTemplate < AuditLog::Transformers::Base
      VALID_STATE_NAMES = %w[enabled disabled].freeze

      def initialize(entry, options = {})
        super(entry, options)
      end

      def transform_description
        transform_checklist_template
      end

      private

      # Translation helper method
      # @param key [String] the translation key (without the base path)
      # @param options [Hash] interpolation options for the translation
      # @return [String] the translated text
      def t(key, options = {})
        I18n.t("audit_log.checklist_template.description.#{key}", **options)
      end

      # Main transformation method that routes to appropriate handler based on action type
      # @return [Array<String>] array of humanized change descriptions
      def transform_checklist_template
        properties = extract_properties
        changes = extract_changes
        humanized_changes = []

        case @action.to_sym
        when :create
          humanized_changes.concat(handle_create(properties))
        when :update
          humanized_changes.concat(handle_update(changes, properties))
        when :destroy
          humanized_changes << handle_delete(properties)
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

      # Handles create action for checklist templates
      # @param properties [Hash] the properties from the audit log entry
      # @return [Array<String>] array containing the creation message
      def handle_create(properties)
        checklist_name = properties[:name]
        return [] if checklist_name.blank?

        [t("create", { name: checklist_name })]
      end

      # Handles delete action for checklist templates
      # @param properties [Hash] the properties from the audit log entry
      # @return [String] the deletion message
      def handle_delete(properties)
        checklist_name = properties[:name]
        return '' if checklist_name.blank?

        t("delete", { name: checklist_name })
      end

      # Handles update action for checklist templates
      # Processes changes to items, state, name, description, and other attributes
      # @param changes [Hash] the changes from the audit log entry
      # @param properties [Hash] the properties from the audit log entry
      # @return [Array<String>] array of humanized change descriptions
      def handle_update(changes, properties)
        checklist_name = properties[:name]
        return [] if checklist_name.blank?

        humanized_changes = []
        state_changes = handle_state_changes(changes, checklist_name)
        humanized_changes.concat(state_changes)
        return humanized_changes if state_changes.any?
        humanized_changes << t("update.generic_template", { name: checklist_name })
        humanized_changes.concat(handle_items_changes(changes, properties))
        humanized_changes.concat(handle_attribute_changes(changes, checklist_name))

        (humanized_changes.length > 1) ? humanized_changes : []
      end

      # Handles changes to checklist items (added, removed, modified)
      # @param changes [Hash] the changes hash
      # @param properties [Hash] the properties hash containing current item state
      # @return [Array<String>] array of humanized item change descriptions
      def handle_items_changes(changes, properties)
        return [] unless changes.key?(:items)

        items_changes = changes[:items]
        handle_checklist_items_changes(items_changes, properties)
      end

      # Handles state/enabled changes (enabled/disabled)
      # @param changes [Hash] the changes hash
      # @param checklist_name [String] the name of the checklist template
      # @return [Array<String>] array of humanized state change descriptions
      def handle_state_changes(changes, checklist_name)
        humanized_changes = []

        changes.each do |attribute, state_change|
          next unless attribute.to_sym == :state_name

          old_state_name, new_state_name = state_change
          next if old_state_name == new_state_name || !VALID_STATE_NAMES.include?(new_state_name.to_s)

          humanized_changes << t("update.#{new_state_name}", { name: checklist_name })
        end

        humanized_changes
      end

      # Handles changes to other attributes (name, description, etc.)
      # @param changes [Hash] the changes hash
      # @param checklist_name [String] the name of the checklist template
      # @return [Array<String>] array of humanized attribute change descriptions
      def handle_attribute_changes(changes, checklist_name)
        humanized_changes = []

        changes.each do |attribute, state_change|
          case attribute.to_sym
          when :name
            humanized_changes << handle_name_change(state_change)
          when :description
            humanized_changes << handle_description_change(state_change)
          end
        end

        humanized_changes.compact
      end

      # Handles name change
      # @param state_change [Array] [old_name, new_name]
      # @return [String, nil] the humanized name change description
      def handle_name_change(state_change)
        old_name, new_name = state_change
        return nil if old_name == new_name

        t("update.name", { old_name: old_name, new_name: new_name })
      end

      # Handles description change
      # @param state_change [Array] [old_value, new_value]
      # @return [String, nil] the humanized description change description
      def handle_description_change(state_change)
        old_value, new_value = state_change
        return nil if old_value == new_value

        t("update.description", {
          old_value: old_value.presence || I18n.t('js_translations.none'),
          new_value: new_value.presence || I18n.t('js_translations.none')
        })
      end

      # Handles changes to checklist items (added, removed, modified)
      # Handles hash format: {added: [], removed: [], updated: [...]}
      # @param items_changes [Hash] hash with added, removed, and updated keys
      # @param properties [Hash] the properties hash containing current item state
      # @return [Array<String>] array of humanized item change descriptions
      def handle_checklist_items_changes(items_changes, properties)
        return [] unless items_changes.is_a?(Hash)

        humanized_changes = []
        humanized_changes.concat(handle_added_items_from_hash(items_changes).compact)
        humanized_changes.concat(handle_removed_items_from_hash(items_changes).compact)
        humanized_changes.concat(handle_updated_items_from_hash(items_changes, properties).compact)

        humanized_changes
      end

      # Handles items that were added
      # @param items_changes [Hash] hash with added key containing array of added items
      # @return [Array<String>] array of humanized added item descriptions
      def handle_added_items_from_hash(items_changes)
        added_items = items_changes[:added] || []
        return [] unless added_items.is_a?(Array)

        added_items.flat_map do |item|
          item_name = item_name_from_item(item)
          next if item_name.blank?

          messages = [t("update.added_item", { item_name: item_name })]
          messages << t("update.marked_mandatory", { item_name: item_name }) if item[:mandatory] == true
          messages
        end
      end

      # Handles items that were removed
      # @param items_changes [Hash] hash with removed key containing array of removed items
      # @return [Array<String>] array of humanized removed item descriptions
      def handle_removed_items_from_hash(items_changes)
        removed_items = items_changes[:removed] || []
        return [] unless removed_items.is_a?(Array)

        removed_items.map do |item|
          item_name = item_name_from_item(item)
          next if item_name.blank?

          t("update.removed_item", { item_name: item_name })
        end
      end

      # Handles items that were updated
      # @param items_changes [Hash] hash with updated key containing array of updated items with their changes
      # @param properties [Hash] the properties hash containing current item state
      # @return [Array<String>] array of humanized updated item descriptions
      def handle_updated_items_from_hash(items_changes, properties)
        updated_items = items_changes[:updated] || []
        return [] unless updated_items.is_a?(Array)

        updated_items.flat_map do |item_changes|
          process_updated_item_changes(item_changes, properties)
        end
      end

      # Processes changes for a single updated item
      # Item changes format: {id: "...", mandatory: [old, new], title: [old, new], ...}
      # @param item_changes [Hash] hash containing item id and its changes
      # @param properties [Hash] the properties hash containing current item state
      # @return [Array<String>] array of humanized change descriptions
      def process_updated_item_changes(item_changes, properties)
        return [] unless item_changes.is_a?(Hash)

        humanized_changes = []
        humanized_changes.concat(handle_mandatory_change(item_changes, properties))
        humanized_changes.concat(handle_title_or_name_change(item_changes))

        humanized_changes
      end

      # Handles mandatory flag changes for an item
      # @param item_changes [Hash] hash containing item id and mandatory change
      # @param properties [Hash] the properties hash containing current item state
      # @return [Array<String>] array containing the mandatory change description or empty array
      def handle_mandatory_change(item_changes, properties)
        return [] unless item_changes.key?(:mandatory)

        old_mandatory, new_mandatory = item_changes[:mandatory]
        return [] if old_mandatory == new_mandatory

        item_id = item_changes[:id]
        item_name = extract_item_name_from_properties(item_id, properties)
        return [] if item_name.blank?

        if new_mandatory == true
          [t("update.marked_mandatory", { item_name: item_name })]
        else
          [t("update.removed_mandatory", { item_name: item_name })]
        end
      end

      # Handles title or name changes for an item
      # @param item_changes [Hash] hash containing title or name change
      # @return [Array<String>] array containing the name change description or empty array
      def handle_title_or_name_change(item_changes)
        if item_changes.key?(:title)
          handle_title_change(item_changes[:title])
        elsif item_changes.key?(:name)
          handle_name_change_for_item(item_changes[:name])
        else
          []
        end
      end

      # Handles title change
      # @param title_change [Array] [old_title, new_title]
      # @return [Array<String>] array containing the change description or empty array
      def handle_title_change(title_change)
        old_title, new_title = title_change
        return [] unless old_title.present? && new_title.present? && old_title != new_title

        [t("update.modified_item", { old_value: old_title, new_value: new_title })]
      end

      # Handles name change
      # @param name_change [Array] [old_name, new_name]
      # @return [Array<String>] array containing the change description or empty array
      def handle_name_change_for_item(name_change)
        old_name, new_name = name_change
        return [] unless old_name.present? && new_name.present? && old_name != new_name

        [t("update.modified_item", { old_value: old_name, new_value: new_name })]
      end

      # Extracts item name from properties by looking up the item by id
      # Properties always contain the current state of items with their titles
      # @param item_id [String] the id of the item to look up
      # @param properties [Hash] the properties hash containing current item state
      # @return [String, nil] the item name (title) or nil if not found
      def extract_item_name_from_properties(item_id, properties)
        return nil unless item_id.present? && properties.is_a?(Hash)

        items = properties[:items]
        return nil unless items.is_a?(Array)

        item = items.find { |i| i.is_a?(Hash) && i[:id] == item_id }
        return nil unless item.is_a?(Hash)

        item[:title]
      end

      # Extracts the unique identifier for an item
      # Tries multiple possible keys to find the ID
      # @param item [Hash] the item hash
      # @return [Object, nil] the item ID or nil if not found
      def item_id(item)
        return nil unless item.is_a?(Hash)

        item[:id]
      end

      # Extracts the display name for an item
      # Tries multiple possible keys to find the name
      # @param item [Hash] the item hash
      # @return [String, nil] the item name or nil if not found
      def item_name_from_item(item)
        return nil unless item.is_a?(Hash)

        item[:title]
      end
    end
  end
end
