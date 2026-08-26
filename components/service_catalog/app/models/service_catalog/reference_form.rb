# frozen_string_literal: true
module ServiceCatalog
  class ReferenceForm < ::ServiceForm
    include LookupFields::Constants
    include ::FormFieldConcerns::FormConfiguration
    include ::ReferenceFormConcerns::Translation
    include ::WorkspaceConcerns::DefaultWorkspaceGenerator

    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
    mod :service_catalog
    CUSTOM_DB_COLUMNS = {
      # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      varchar_255: { column_name: 'string_ri_', column_limits: 100 },
      integer_11: { column_name: 'integer_ri_', column_limits: 100 },
      date_time: { column_name: 'datetime_ri_', column_limits: 100 },
      tiny_int_1: { column_name: 'boolean_ri_', column_limits: 100 },
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
      text: { column_name: 'text_ri_', column_limits: 100 },
      decimal: { column_name: 'decimal_ri_', column_limits: 100 },
      bigint: { column_name: 'bigint_ri_', column_limits: 100 },
      lf_bigint: { column_name: 'lf_bigint_', column_limits: 100 },
      msf_ri: { column_name: 'msf_ri_', column_limits: 100 },
      mediumtext: { column_name: 'richtext_', column_limits: 100 },
      attachment: { column_name: 'attachment_ri_', column_limits: 100 }
    }.freeze

    CONTENT_LIMIT = 2000

    CUSTOM_FIELDS_SUPPORTED = [
      :custom_text,
      :custom_dropdown,
      :custom_checkbox,
      :custom_paragraph,
      :custom_date_time,
      :custom_number,
      :custom_decimal,
      :custom_big_number,
      :custom_lookup_bigint,
      :custom_url,
      :custom_static_rich_text,
      :custom_rich_text,
      :custom_attachment
    ].freeze

    FORM_OPTIONS = {
      unique_attributes: 'name',
      ng_identifier: 'form_id'
    }.freeze

    acts_as_form field_class: 'ServiceCatalog::ReferenceFormField',
                 form_id: 'service_form_id',
                 legacy_field_types_support: true

    include LookupFields::LegacyConstants

    # save_flag when true returns field object. When it is false, we get boolean(true/false).
    def create_field(field = {}, save_flag = true)
      field = super
      if save_flag && field.errors.empty?
        handle_field_configuration(field, :populate_configuration)
        push_field_to_central(field, :create)
        remove_translations
        clear_shared_field_cache(field)
      end
      field
    end

    # save_flag when true returns field object. When it is false, we get boolean(true/false).
    def update_field(field_id, field_details, save_flag = true)
      store_old_field(field_id)
      field = super
      if field.present? && save_flag && field.errors.empty?
        handle_field_configuration(field, :handle_configuration_on_update)
        push_field_to_central(field, update_operation(field))
        remove_translations if translation_attrs_modified?(field)
        clear_shared_field_cache(field)
      end
      field
    end

    def derivable_forms
      workspace.catalog_items.active.includes(:category)
    end

    def flat_visible_fields
      flat_fields.select { |field| field if !field.deleted and !field.archived? and (field.root_field.blank? || !field.root_field.archived?) }
    end

    def active_fields
      fields.select { |field| !field.deleted? && !field.archived? }
    end

    def self.find_shared_field(field_id, workspace: Workspace.current)
      workspace ||= Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
      return nil unless workspace

      reference_form = workspace.service_catalog_reference_form
      return nil unless reference_form

      reference_form.flat_visible_fields.detect { |f| f.id == field_id }
    end

    private

    def config_field_module_type
      :ServiceCatalogSharedFieldConfiguration
    end

    # Overrided method from FormConfiguration
    def populate_field_api_name
      flat_fields.each do |field|
        field.safe_send(:set_im_api_name)
        field.safe_send(:set_field_choices_api_name)
      end
      populate_field_configurations
    end

    # Overrided method from FormConfiguration
    def populate_field_configurations
      deleted_fields = flat_fields.select(&:deleted?)
      field_model_class = Object.const_get(self.class.const_get('FIELD_CLASS')) # This returns model class object ServiceCatalog::ReferenceForm
      field_model_class.bulk_handle_configuration(deleted_fields, flat_fields - deleted_fields, config_field_module_type)
    end

    # Overrided method from FormConfiguration
    def remove_field_configurations
      InstanceManagement::InstanceConfiguration.remove_child_field_configurations(api_name, workspace.try(:api_name), safe_send(:configuration_name), config_field_module_type)
    end

    def handle_field_configuration(field, configuration_action)
      field.safe_send(configuration_action)
      field.fields.each { |f| handle_field_configuration(f, configuration_action) }
    end

    def store_old_field(field_id)
      field = find_field_by(:id, field_id)
      return if field.blank?
      @old_field_hash = [:label, :placeholder, :required, :deleted, :choices, :field_options].index_with { |attribute| field.send(attribute) }
    end

    def push_field_to_central(field, operation)
      return if sneaky_update?(field, operation)
      field.central_v2_operation = operation
      field.push_to_central_v2
    end

    def update_operation(field)
      compute_central_changes(field)
      field.deleted ? :destroy : :update
    end

    def compute_central_changes(field)
      attribute_changes_hash = %i(label placeholder required deleted choices).each_with_object({}) do |attribute, changes_hash|
        if @old_field_hash[attribute] != field.send(attribute)
          changes_hash[attribute] = (attribute == :choices) ? [] : [@old_field_hash[attribute], field.send(attribute)]
        end
      end
      option_changes_hash = %w(
        displayed_to_requester displayed_to_approver requester_can_edit date_only visible_in_portal conditions same_as_agent
        content_name archived prepopulation_value validation_constraint validation_error_message validation_type
        max_attachment_limit allowed_file_types
      ).each_with_object({}) do |option, changes_hash|
        changes_hash["fo_#{option}"] = [@old_field_hash[:field_options][option], field.field_options[option]] if @old_field_hash[:field_options][option] != field.field_options[option]
      end
      field.central_changes = attribute_changes_hash.merge(option_changes_hash)
    end

    def sneaky_update?(field, operation)
      operation == :update && [nil, {}].include?(field.central_changes)
    end

    def clear_shared_field_cache(field)
      # Clear cache for the field itself
      # Use workspace from cache to avoid N+1 query
      target_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      return unless target_workspace

      target_workspace.clear_service_catalog_shared_field_picklist_from_cache(field.id)

      # Clear cache for nested fields (dependent dropdowns)
      field.fields.each do |nested_field|
        clear_shared_field_cache(nested_field)
      end if field.respond_to?(:fields) && field.fields.present?
    end
  end
end
