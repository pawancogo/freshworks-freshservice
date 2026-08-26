# frozen_string_literal: true

module Itil
  class ChangeFieldService < ApplicationService
    attr_reader :module_type, :parent_field
    attr_accessor :field_details

    def initialize(field_details, parent_field = nil)
      @field_details = field_details
      @module_type = fetch_module_type
      @parent_field = parent_field
    end

    def create_field
      nested_fields = field_details.delete(:levels)
      set_field_name(field_details)
      set_field_options

      custom_field = build_custom_field
      raise InstanceManagement::Exceptions::NameTakenException if name_taken?(custom_field, field_details[:label])
      is_saved = custom_field.save!

      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(custom_field&.field_type&.to_s)
        nested_fields.each do |nested_field|
          is_saved = create_nested_field(custom_field, nested_field)
          custom_field.destroy unless is_saved
        end
      end
      is_saved ? custom_field : nil
    end

    def create_dependent_field
      create_nested_field(parent_field, field_details)
    end

    private

    def fetch_module_type
      :change
    end

    def model_datasource
      Itil::ChangeField
    end

    def set_field_name(field_data, parent_field = nil)
      field_data[:name] ||= generate_field_name(field_data[:label])
      return if field_data.dig(:field_type)&.include?('default_') || parent_field&.field_type == 'default_category'
      field_data[:name] += "_#{Account.current.id}"
    end

    def set_field_options
      return unless module_type == :change
      field_details[:field_options] ||= get_default_field_options(field_details[:field_type])
    end

    def build_custom_field
      custom_field = model_datasource.new(field_details)
      custom_field.workspace_id = field_details[:workspace_id]
      custom_field.build_field_mapping(field_details) unless custom_field.ws_field_mappings
      custom_field
    end

    def create_nested_field(custom_field, nested_field)
      return false if nested_field[:label].blank? || nested_field[:level].blank?
      nested_field[:workspace_id] = custom_field.workspace_id
      set_field_name(nested_field, custom_field)
      nested_custom_field = custom_field.nested_fields.build(nested_field.slice(*Itil::CustomField::ITIL_NESTED_FIELD_ACCESSIBLE_KEYS))
      nested_custom_field.workspace_id = custom_field.workspace_id
      nested_custom_field.save
    end

    def generate_field_name(label)
      invalid_start_char = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '_', ' ']
      label = label.gsub(/[^ _0-9a-zA-Z]+/, '')
      label = "rand#{rand(9999_9999)}" if label.blank?
      label = 'cf_' + label if invalid_start_char.index(label[0])
      "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}"
    end

    def get_default_field_options(field_type)
      return nil if field_type == 'default_workspace'.freeze
      Itil::EnrichRfcFormFields.get_field_options(field_type).deep_stringify_keys!
    end

    def name_taken?(field, label)
      # ref: app/controllers/itil/custom_form_fields_controller.rb:name_taken?
      name_labels_array = [field.name, label.downcase]
      (existing_field_names & name_labels_array).any?
    end

    def existing_field_names
      existing_field_names = Workspace.bound_identifier.safe_send("#{module_type.downcase}_fields_from_cache").each_with_object([]) do |field, sample_array|
        sample_array << field.name
        field.nested_fields.each { |nested_field| sample_array << nested_field.name } if field.nested_field? or field.category_field?
      end
      Workspace.bound_identifier.change_planning_fields_from_cache.each { |planning_field| existing_field_names << planning_field.name } if module_type == :change
      existing_field_names
    end
  end
end
