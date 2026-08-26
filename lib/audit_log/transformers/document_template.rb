# frozen_string_literal: true

module AuditLog
  module Transformers
    class DocumentTemplate < AuditLog::Transformers::Base
      include ::LookupFields::Constants

      WORKSPACE_DEFAULT = 'Workspace Default'

      def initialize(entry, options = {})
        super(entry, options)
      end

      def transform_description
        transform_document_template
      end

      private

      def t(key, options = {})
        I18n.t("audit_log.document_template.description.#{key}", **options)
      end

      def transform_document_template
        properties = @entry[:content][:properties] || {}
        humanized_changes = []
        @entry[:content][:changes].each do |attribute, state_change|
          case @action.to_sym
          when :create
            result = handle_create_changes(attribute, state_change, properties)
            humanized_changes.concat(Array.wrap(result)) if result.present?
          when :update
            result = handle_update_changes(attribute, state_change, properties, humanized_changes)
            humanized_changes.concat(Array.wrap(result)) if result.present?
          end
        end
        humanized_changes << t("delete", { name: properties[:name] }) if @action.eql?('destroy')
        humanized_changes.compact
        end

      def handle_create_changes(attribute, state_change, properties)
        case attribute
        when :name
          t("create.name", { name: properties[:name] })
        when :description
          t("create.description")
        when :attachment
          t("attachment", { file_name: state_change[:name].last })
        when :configs
          transform_config_changes(state_change, false)
        when :esign_app_name
          t("create.esign_provider", { provider_name: esign_provider_display_name(state_change.last) })
        when :storage_app_name
          t("create.storage_provider", { provider_name: state_change.last })
        when :form
          transform_form_field_changes(state_change[:fields], false)
          t("create.storage_provider", { provider_name: storage_provider_display_name(state_change.last) })
        else
          return
        end
      end

      # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
      def handle_update_changes(attribute, state_change, properties, humanized_changes)
        old_value, new_value = state_change
        case attribute
        when :name
          t("update.name", { old_name: old_value, new_name: new_value })
        when :description
          t("update.description")
        when :state
          t("update.state.#{new_value}", { name: properties[:name] })
        when :configs
          transform_config_changes(old_value, true)
        when :attachment
          t("attachment", { file_name: state_change[:name].last })
        when :esign_app_name
          t("update.esign_provider", { old_name: (esign_provider_display_name(old_value) || WORKSPACE_DEFAULT), new_name: (esign_provider_display_name(new_value) || WORKSPACE_DEFAULT) })
        when :storage_app_name
          transform_storage_changes(old_value, new_value)
        when :storage_config
          t("update.storage_path") if new_value.present?
        when :form
          transform_form_field_changes(state_change[:fields], true)
        when :deleted
          return unless new_value == true
          humanized_changes.clear
          @action = :delete
          t("delete", { name: properties[:name] })
        else
          return
        end
      end

      def transform_form_field_changes(form_field_changes, is_update = false)
        return [] if form_field_changes.blank? && ::Account.current.esm_doc_list_view?
        messages = []
        form_field_changes.each do |field_change|
          old_value, new_value = field_change
          messages << t("update.form_field", { label: old_value[:label], old_type: old_value[:type], new_type: new_value[:type] }) if old_value[:type].present? && is_update
          messages << t("update.form_field_required.#{new_value[:required] ? 'mandatory' : 'not_mandatory'}", { label: old_value[:label] }) if new_value.key?(:required) && is_update

          # Handle dropdown choice changes
          messages.concat(transform_choice_changes(old_value[:label], old_value[:choices] || [], new_value[:choices] || [])) if old_value[:choices].present? || new_value[:choices].present?

          # Handle field options changes
          messages.concat(transform_field_options_changes(old_value, new_value, is_update)) if old_value.key?(:field_options) || new_value.key?(:field_options)
        end
        messages
      end

      def transform_field_options_changes(old_value, new_value, is_update = false)
        messages = []
        # Handle data_source for lookup fields
        old_data_source = old_value[:field_options]&.dig(:data_source)
        new_data_source = new_value[:field_options]&.dig(:data_source)

        if old_data_source != new_data_source && new_data_source.present?
          if is_update && old_data_source.present?
            # Update operation: use form_field_data_source_update
            messages << t("update.form_field_data_source_update", {
              label: old_value[:label],
              old_data_source: data_source_display_name(old_data_source),
              new_data_source: data_source_display_name(new_data_source)
            })
          else
            # Create operation (old_data_source is nil or not present)
            messages.concat(add_create_data_source_message(old_value, new_value, new_data_source))
          end
        end

        # Handle display_attribute for lookup fields
        old_display_attribute = old_value[:field_options]&.dig(:display_attribute)
        new_display_attribute = new_value[:field_options]&.dig(:display_attribute)

        if is_update && old_display_attribute != new_display_attribute && (old_display_attribute.present? || new_display_attribute.present?) && new_display_attribute != ''
          messages << t("update.form_field_display_attribute", {
            label: old_value[:label] || new_value[:label],
            old_display_attribute: old_display_attribute || 'None',
            new_display_attribute: new_display_attribute || 'None'
          })
        end
        messages
      end

      # This method is used to add the create data source message to the humanized changes
      def add_create_data_source_message(old_value, new_value, new_data_source)
        new_data_source_name = data_source_display_name(new_data_source)
        field_label = old_value[:label] || new_value[:label]
        display_value = new_value[:field_options]&.dig(:display_attribute)

        if new_data_source != DATA_SOURCES_BY_TOKEN[:locations].to_s && display_value.present?
          [t("create.form_field_data_source_with_display", {
            label: field_label,
            new_data_source: new_data_source_name,
            display_value: display_value
          })]
        else
          [t("create.form_field_data_source", {
            label: field_label,
            new_data_source: new_data_source_name
          })]
        end
      end

      def transform_choice_changes(field_label, before_choices, after_choices)
        return [] if before_choices.empty? && after_choices.empty?

        # Match choices by index (they are already paired in the arrays)
        max_length = [before_choices.length, after_choices.length].max

        added_choices = []
        removed_choices = []
        modified_choices = []

        max_length.times do |index|
          before_choice = before_choices[index]
          after_choice = after_choices[index]

          # Choice was added (before_choice has value nil, after_choice has a value)
          if before_choice && before_choice[:value].nil? && after_choice && after_choice[:value].present?
            added_choices << after_choice[:value]
          # Choice was removed (before_choice has a value, after_choice has value nil)
          elsif before_choice && before_choice[:value].present? && after_choice && after_choice[:value].nil?
            removed_choices << before_choice[:value]
          # Choice was modified (both have values but they're different)
          elsif before_choice && after_choice && before_choice[:value].present? && after_choice[:value].present? && before_choice[:value] != after_choice[:value]
            modified_choices << { old_value: before_choice[:value], new_value: after_choice[:value] }
          end
        end

        add_choice_change_messages(field_label, added_choices, removed_choices, modified_choices)
      end
      # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

      def add_choice_change_messages(field_label, added_choices, removed_choices, modified_choices)
        messages = []
        # Group added choices together
        if added_choices.any?
          key = (added_choices.length == 1) ? "update.form_field_choice_added_singular" : "update.form_field_choice_added"
          messages << t(key, {
            label: field_label,
            choice_values: added_choices.join(", ")
          })
        end

        # Group removed choices together
        if removed_choices.any?
          key = (removed_choices.length == 1) ? "update.form_field_choice_removed_singular" : "update.form_field_choice_removed"
          messages << t(key, {
            label: field_label,
            choice_values: removed_choices.join(", ")
          })
        end

        # Modified choices (individual messages)
        modified_choices.each do |choice|
          messages << t("update.form_field_choice_modified", {
            label: field_label,
            old_value: choice[:old_value],
            new_value: choice[:new_value]
          })
        end
        messages
      end

      def transform_config_changes(changes, is_update = false)
        messages = []
        messages.concat(transform_sign_changes(changes.dig(:signature_info))) if changes.dig(:signature_info).present?
        messages.concat(transform_delete_documents_on_ticket_delete_changes(changes.dig(:delete_documents_on_ticket_delete))) if changes.dig(:delete_documents_on_ticket_delete).present? && is_update
        messages
      end

      def transform_delete_documents_on_ticket_delete_changes(delete_documents_on_ticket_delete_changes)
        return [] if delete_documents_on_ticket_delete_changes.blank?
        old_value, new_value = delete_documents_on_ticket_delete_changes
        return [] unless old_value != new_value
        [t("update.delete_documents_on_ticket_delete.#{new_value ? 'enabled' : 'disabled'}")]
      end

      def transform_sign_changes(sign_changes)
        messages = []
        sign_changes.each do |action, sign_info|
          if action.eql?(:reorder)
            messages.concat(sign_info.map { |sign| t("signature.#{action}", {name: sign[:name], old_order: sign[:order].first, new_order: sign[:order].last}) })
          else
            messages.concat(sign_info.map { |sign| t("signature.#{action}", {name: sign[:name], order: sign[:order]}) })
          end
        end
        messages
      end

      def transform_storage_changes(old_value, new_value)
        if old_value.blank?
          t("create.storage_provider", { provider_name: storage_provider_display_name(new_value) })
        elsif old_value.present? && new_value.present?
          t("update.storage_provider", { old_name: storage_provider_display_name(old_value), new_name: storage_provider_display_name(new_value) })
        end
      end

      def data_source_display_name(data_source_id)
        return 'None' if data_source_id.blank?
        translation_key = "#{I18N_PREFIX_DS}#{DATA_SOURCES_TOKEN_BY_KEY[data_source_id.to_i]}"
        I18n.t(translation_key, default: 'None')
      end

      def storage_provider_display_name(provider_name)
        DocTemplate::Constants::STORAGE_PROVIDERS_DISPLAY_NAMES[provider_name.to_s]
      end

      def esign_provider_display_name(provider_name)
        DocTemplate::Constants::ESIGN_PROVIDERS_DISPLAY_NAMES[provider_name.to_s]
      end
    end
  end
end
