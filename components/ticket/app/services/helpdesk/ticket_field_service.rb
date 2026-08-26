# frozen_string_literal: true
module Helpdesk
  class TicketFieldService < ApplicationService
    attr_reader :field_details, :section, :parent_field, :operation

    def initialize(args)
      @field_details = args[:field_details]
      @section = args[:section]
      @parent_field = args[:parent_field]
      @operation = args[:operation] || :create
    end

    def create_field
      nested_fields = field_details.delete(:levels)

      if field_details[:field_options].present?
        %w[agent_choices requester_choices].each do |key|
          field_details[:field_options][key.to_sym] = field_details[:field_options].delete(key) if field_details[:field_options].dig(key).present?
          field_details[:field_options][key.to_sym]&.each(&:deep_symbolize_keys!)
        end
      end

      set_field_name(field_details)
      ticket_field = build_ticket_field
      field_details[:choices].map! { |choice| choice.merge(can_build: true) } if ticket_field.source_field?

      is_saved = ticket_field.save!
      create_nested_fields(ticket_field, nested_fields, is_saved) if is_saved && nested_field_valid?(ticket_field)

      is_saved ? ticket_field : nil
    end

    def build_ticket_section
      build_ticket_section_picklist_mappings if field_details[:picklist_ids].present?
      return if @section.section_picklist_mappings.blank?
      build_ticket_section_fields if field_details[:section_fields].present?
      @section.save
    end

    def create_dependent_field
      create_nested_field(parent_field, field_details)
    end

    private

    def build_ticket_field
      ticket_field = Account.current.ticket_fields.build(field_details.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
      ticket_field.flexifield_def_entry = FlexifieldDefEntry.new(flexifield_meta_data(field_details)) unless ticket_field.workspace_field? || non_flexi_field?(ticket_field)
      ticket_field.build_field_mapping(field_details) if ticket_field.ws_field_mappings.blank? && !ticket_field.workspace_field?
      raise InstanceManagement::Exceptions::NameTakenException if ticket_field_and_nested_field_names.include?(ticket_field.name)
      ticket_field
    end

    def create_nested_fields(ticket_field, nested_fields, is_saved)
      nested_fields.each do |nested_field|
        create_nested_field(ticket_field, nested_field, is_saved)
      end
    end

    def create_nested_field(ticket_field, nested_field, is_saved = false)
      return false if nested_field[:label].blank? || nested_field[:level].blank? || ticket_field.nested_ticket_fields.map(&:level).include?(nested_field[:level])

      nested_field[:workspace_id] = ticket_field.workspace_id
      set_field_name(nested_field, ticket_field)
      nested_ticket_field = ticket_field.nested_ticket_fields.build(nested_field.slice(*Import::CustomField::TICKET_NESTED_FIELD_ACCESSIBLE_KEYS))
      nested_ticket_field.workspace_id = ticket_field.workspace_id
      nested_ticket_field.flexifield_def_entry = FlexifieldDefEntry.new(flexifield_meta_data(nested_field)) if !ticket_field.workspace.try(:global_workspace?)
      is_saved = nested_ticket_field.save
      ticket_field.destroy if !is_saved && operation == :create
      is_saved
    end

    def flexifield_meta_data(field_data)
      {
        flexifield_def_id: Account.current.ticket_field_def.id,
        flexifield_coltype: field_data.delete(:type) || 'dropdown', # nested fields type handling
        flexifield_alias: field_data[:name],
        flexifield_order: field_data[:position] || 1, # nested fields position handling
        import_id: field_data[:import_id],
        workspace_id: field_data[:workspace_id]
      }
    end

    def set_field_name(field_data, parent_field = nil)
      field_data[:name] = field_data[:name] || generate_field_name(field_data[:label])
      return if field_data.dig(:field_type)&.include?('default_') || parent_field&.field_type == 'default_category'
      field_data[:name] = "#{field_data[:name]}_#{Account.current.id}".squeeze('_')
    end

    def generate_field_name(label)
      invalid_start_char = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '_', ' ']
      label = label.gsub(/[^ _0-9a-zA-Z]+/, '')
      label = "rand#{rand(9999_9999)}" if label.blank?
      label = 'cf_' + label if invalid_start_char.index(label[0])
      "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}"
    end

    def non_flexi_field?(ticket_field)
      (ticket_field.field_type.to_s.eql?('custom_content') || Import::CustomField::PREFIX_KEY_FIELDS.key?(ticket_field.field_type.to_s) || ticket_field.global_field_preferred_col? || ticket_field.is_default_field?)
    end

    def nested_field_valid?(ticket_field)
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(ticket_field.field_type.to_s)
    end

    def build_ticket_section_picklist_mappings
      field_pl_values = parent_field.picklist_values.map(&:id)
      section_picklist_ids = section.section_picklist_mappings.map(&:picklist_id)

      (field_details[:picklist_ids] - section_picklist_ids).each do |p_id|
        @section.section_picklist_mappings.build(picklist_id: p_id, picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]) if field_pl_values.include?(p_id)
      end

      (section_picklist_ids - field_details[:picklist_ids]).each do |p_id|
        pl_val = @section.section_picklist_mappings.find { |p| p.picklist_id == p_id }
        pl_val.destroy if pl_val
      end
    end

    def build_ticket_section_fields
      field_details[:section_fields].each do |sec_field|
        @section.section_fields.build(sec_field.slice(*Import::CustomField::SECTION_FIELD_ACCESSIBLE_KEYS)) if sec_field[:base_field_id].present?
      end
    end

    def ticket_field_and_nested_field_names
      # ref: lib/import/custom_field.rb:ticket_field_and_nested_field_names
      Workspace.bound_identifier.ticket_fields_from_cache.each_with_object([]) do |field, arr|
        if field.name.ends_with?("_#{Account.current.id}")
          arr << field.name
          field.nested_ticket_fields.each { |nested_field| arr << nested_field.name } if field.nested_field?
        end
      end
    end
  end
end
