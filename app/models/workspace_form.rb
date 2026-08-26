# frozen_string_literal: true

class WorkspaceForm < ServiceForm
  include FormService::CustomFieldConfig
  include ::Formserv::FormFieldCentralMethods
  include ::UtilityConcerns::CentralService

  belongs_to_account

  after_commit :clear_cache, prepend: true

  formserv_configs form: :workspace

  FORM_OPTIONS = {
    unique_attributes: 'name, label'
  }.freeze

  acts_as_form field_class: 'WorkspaceFormField',
               form_id: 'workspace_form_id',
               legacy_field_types_support: true,
               custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  central_publishable central_target: :workspace_form, formserv: true

  # Maps custom dropdown field IDs to their corresponding column names.
  # This method caches the result in an instance variable to avoid redundant computations.
  #
  # @return [Hash<Integer, String>] a hash mapping field IDs to column names
  def field_id_to_column_name
    @field_id_to_column_name ||= custom_dropdown_fields.each_with_object({}) { |f, res| res[f.id] = f.column_name }
  end

  # Calculates the field limits by type for custom fields.
  # It initializes the field types with their column limits from the database columns.
  # Then, it groups the custom fields by their field type and updates the usage of each field type.
  # Finally, it merges the result with the initial field types to ensure all field types are included.
  #
  # @return [Hash<Symbol, Integer>] a hash mapping field types to their remaining limits
  def field_limit_by_type
    field_types = {}
    CUSTOM_BLOB_DB_COLUMNS.each do |key, value|
      field_types[key] = value[0][:column_limits]
    end
    CUSTOM_DB_COLUMNS.each do |key, value|
      field_types[key] ||= value[:column_limits]
    end
    field_data_group = custom_fields.group_by { |field| field.field_type }.symbolize_keys
    result = {}
    field_data_group.each do |key, value|
      update_usage(field_data_group, field_types, result, key, value)
    end
    result.reverse_merge!(field_types)
  end

  # Clears the workspace form cache for the associated account.
  # This method is called after a commit to ensure the cache is up-to-date.
  def clear_cache
    Rails.logger.info "WorkspaceForm:: Clear cache called for account: #{account.id}"
    account.clear_workspace_form_from_cache
  end

  private

  # Updates the usage of custom fields by their type.
  # This method adjusts the remaining limits for each field type based on the current usage.
  #
  # @param field_data_group [Hash<Symbol, Array>] a hash grouping custom fields by their field type
  # @param field_types [Hash<Symbol, Integer>] a hash mapping field types to their initial limits
  # @param hsh [Hash<Symbol, Integer>] a hash to store the updated field limits
  # @param key [Symbol] the field type being processed
  # @param value [Array] the custom fields of the current field type
  def update_usage(field_data_group, field_types, hsh, key, value)
    if key.eql?(:custom_text) || key.eql?(:custom_url)
      # Text and URL fields share the same limit
      total_length = field_data_group[:custom_text].length + field_data_group[:custom_url].length
      hsh[:custom_text] = hsh[:custom_url] = field_types[key].to_i - total_length
    elsif key.eql?(:custom_big_number)
      hsh[:custom_number] = field_types[:custom_number].to_i - field_data_group[key].length
    else
      hsh[key] = field_types[key].to_i - value.length
    end
  end
end
