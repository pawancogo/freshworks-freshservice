# frozen_string_literal: true
module AuditLog
  module Transformers
    class FormTemplate < AuditLog::Transformers::ModuleTransformer
      include AuditLog::Transformers::TicketFieldsHelper

      TYPE_TEMPLATE_MAPPING = ::Itil::Template::PARENT_TEMPLATES.freeze
      # We are ignoring these keys as some accounts have date_time field as one and some account has date and time field separately
      # We will have to revisit and add then in the future
      TICKET_IGNORE_KEYS = Set.new(%i[planned_start_date planned_end_date planned_end_date_date planned_end_date_time planned_start_date_date planned_start_date_time]).freeze
      TICKET_ATTRIBUTE_FIELD_MAPPING = {
        'department_id' => 'department',
        'responder_id' => 'agent',
        'group_id' => 'group'
      }.freeze

      DEFAULT_TICKET_FIELDS = %i[subject source status urgency impact priority category group_id responder_id department_id].freeze

      PROPERTIES_HASH = {
        name: :name,
        description: :description,
        es_access_type: :es_access_type,
        template_data: :template_data
      }.deep_freeze

      def initialize(entry, options = {})
        super
        @module_name = module_level_translation('form_template')
        @audit_log_workspace = ::Workspace.find_by(display_id: @properties[:workspace_display_id])
      end

      def humanize_create(humanized_changes)
        humanized_changes << Array.wrap(t('creation', { module_name: @module_name, name: @name }))
        PROPERTIES_HASH.each do |attribute_name, property_name|
          translated_attribute_name = module_level_translation(attribute_name)
          case attribute_name
          when :es_access_type
            change = process_helpdesk_access_for_create(@properties[:es_access_type], @properties[:es_group_accesses])
            humanized_changes << change
          when :template_data
            changes = process_create_ticket_template_data(@properties[property_name])
            humanized_changes.concat(changes)
          else
            change = [t('set_attribute_as', { attribute_name: translated_attribute_name, attribute_val: @properties[property_name] })]
            humanized_changes << change
          end
        end
      end

      def transform_description
        return [] unless ticket_template?
        super
      end

      def humanize_update(humanized_changes, changed_attributes)
        PROPERTIES_HASH.each do |attribute_name, property_name|
          next unless changed_attributes.key?(property_name)
          case attribute_name
          when :template_data
            changes = process_update_ticket_template_data(changed_attributes[property_name])
            humanized_changes.concat(changes)
          else
            change = process_modified_attribute(attribute_name, changed_attributes[property_name])
            humanized_changes << Array.wrap(change)
          end
        end
        humanized_changes.unshift([t('updation', { module_name: @module_name, name: @name })]) if humanized_changes.length > 1
      end

      private

      def process_modified_attribute(attribute, state_change)
        previous_val = get_value_or_default(state_change[0])
        new_val = get_value_or_default(state_change[1])
        attribute_name = module_level_translation(attribute)
        t('update_quotes', {field: attribute_name, previous_val: previous_val, new_val: new_val })
      end

      def module_level_translation(key, options = {})
        payload_type = @entry[:content][:type]
        translation_key = "audit_log.jolt_common.module.#{payload_type}.label.#{key}"
        I18n.t(translation_key, **options)
      end

      def process_create_ticket_template_data(ticket_template_data)
        changes = []
        template_changes = ticket_template_data(ticket_template_data)
        template_changes.each do |field_name, field_changes|
          if large_ticket_field?(field_name)
            translation_key = 'set_attribute_quotes'
            field_changes[:attribute_val] = nil
          else
            translation_key = 'set_attribute_as'
          end
          changes << [t(translation_key, field_changes)]
        end
        changes
      end

      def update_large_field_key(field_name)
        if large_ticket_field?(field_name)
          'update_large_fields_quotes'
        else
          'update_quotes'
        end
      end

      def process_update_ticket_template_data(ticket_template_data)
        old_template_changes = ticket_template_data(ticket_template_data[0])
        new_template_changes = ticket_template_data(ticket_template_data[1])
        changes = []
        old_template_changes.each do |field_name, field_changes|
          translation_key = update_large_field_key(field_name)
          if new_template_changes.key?(field_name)
            new_val = new_template_changes[field_name][:attribute_val]
            next if new_val == field_changes[:attribute_val]
          else
            new_val = get_none_value
          end
          changes << [t(translation_key, { field: field_changes[:attribute_name], previous_val: field_changes[:attribute_val], new_val: new_val })]
        end

        new_template_changes.each do |field_name, field_changes|
          next if old_template_changes.key?(field_name)
          translation_key = update_large_field_key(field_name)
          changes << [t(translation_key, { field: field_changes[:attribute_name], previous_val: get_none_value, new_val: field_changes[:attribute_val] })]
        end
        changes
      end

      def large_ticket_field?(ticket_field_name)
        field = get_ticket_field(ticket_field_name)
        return false unless field
        field.field_type == 'custom_paragraph'
      end

      def ticket_template_data(ticket_template_data)
        template_changes = {}
        ticket_template_data.each do |ticket_field_name, ticket_field_value|
          next unless process_attribute?(ticket_field_name, @action)
          ticket_field = get_ticket_field(ticket_field_name)
          change = case
          when ticket_field_name == :sub_category || ticket_field_name == :item_category
            { attribute_name: I18n.t("ticket_fields.form_fields.#{ticket_field_name}"), attribute_val: ticket_field_value }
          when nested_field?(ticket_field_name)
            nested_ticket_field = workspace_nested_ticket_fields[ticket_field_name.to_s]
            { attribute_name: nested_ticket_field.translated_label, attribute_val: ticket_field_value }
          when ticket_field_name == :tags
            { attribute_name: I18n.t('ticket_fields.fields.tags'), attribute_val: ticket_field_value }
          when ticket_field.nil?
            { attribute_name: I18n.t('audit_log.jolt_common.label.deleted_field'), attribute_val: ticket_field_value }
          when ticket_field.archived_field?
            { attribute_name: I18n.t('audit_log.jolt_common.label.archived_field'), attribute_val: ticket_field_value }
          when DEFAULT_TICKET_FIELDS.include?(ticket_field_name)
            translated_attribute_name = get_translated_field_name(ticket_field_name)
            translated_attributed_value = get_ticket_field_values(ticket_field, ticket_field_value, current_workspace: @audit_log_workspace)
            { attribute_name: translated_attribute_name, attribute_val: translated_attributed_value }
          when custom_field?(ticket_field_name)
            ticket_field = get_ticket_field(ticket_field_name)
            # multi select custom location dropdown stores in DB with empty value when no value is selected
            next if ticket_field.all_lookup_field? && ticket_field_value.blank?
            ticket_value = get_ticket_field_values(ticket_field, ticket_field_value, current_workspace: @audit_log_workspace)
            { attribute_name: ticket_field.translated_label, attribute_val: ticket_value }
          end
          template_changes[ticket_field_name] = change if change
        end
        template_changes
      end

      def ticket_template?
        @properties[:template_type] == TYPE_TEMPLATE_MAPPING[:ticket]
      end

      def process_attribute?(attribute_name, action)
        return false if TICKET_IGNORE_KEYS.include?(attribute_name)
        case attribute_name
          when :es_access_type, :es_group_accesses
            action == :create
          else
            true
        end
        true
      end

      def custom_field?(field_name)
        ticket_field = get_ticket_field(field_name)
        ticket_field && !ticket_field.default?
      end

      def get_ticket_field(field_name)
        field_name = field_name.to_s
        normalized_field_name = TICKET_ATTRIBUTE_FIELD_MAPPING[field_name] || field_name
        workspace_ticket_fields[normalized_field_name]
      end

      def get_translated_field_name(field_name)
        ticket_field = get_ticket_field(field_name)
        return field_name unless ticket_field
        translated_ticket_field_label(ticket_field)
      end

      def translated_ticket_field_label(field)
        if field.is_a?(Helpdesk::TicketField)
          ticket_field_label(field)
        elsif field.is_a?(Helpdesk::NestedTicketField)
          field.translated_label
        end
      end  

      def workspace_ticket_fields
        @workspace_ticket_fields ||= begin
          return {} unless @audit_log_workspace
          @audit_log_workspace.ticket_fields_from_cache.index_by do |field|
            field.name
          end
        end
      end

      def workspace_nested_ticket_fields
        @workspace_nested_ticket_fields ||= begin
          return {} unless @audit_log_workspace
          @audit_log_workspace.ticket_fields_from_cache.map(&:nested_ticket_fields).flatten.index_by do |field|
            field.name
          end
        end
      end

      def nested_field?(field_name)
        workspace_nested_ticket_fields.include?(field_name.to_s)
      end
    end
  end
end
