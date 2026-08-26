# frozen_string_literal: true
module Sandbox::FieldMapperHelper
  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::Handler::ImportHandler

  def ticket_field_mapper_key(field)
    (field.field_type.eql?('nested_child') || field.field_type.eql?('nested_field')) ? :ticket_nested_field : :ticket
  end

  def itil_field_mapper_key(field)
    return field.module_name if @mod.eql?(ITIL_FIELD_MODEL) && !field.field_type.eql?('nested_field') && !field.field_type.eql?('nested_child')
    return :problem_nested_field if (field.field_type.eql?('nested_child') && field.module_type.eql?(ITIL_PROBLEM_MODEL)) || (field.field_type.eql?('nested_field') && field.module_name.eql?(:problem))
    return :change_nested_field if (field.field_type.eql?('nested_child') && field.module_type.eql?(ITIL_CHANGE_MODEL)) || (field.field_type.eql?('nested_field') && field.module_name.eql?(:change))
    return :release_nested_field if (field.field_type.eql?('nested_child') && field.module_type.eql?(ITIL_RELEASE_MODEL)) || (field.field_type.eql?('nested_field') && field.module_name.eql?(:release))
  end

  def update_col_name(field)
    update_itil_col_name(field) if @mod.eql?(ITIL_FIELD_MODEL) || @mod.eql?(ITIL_NESTED_MODEL)
    update_ticket_col_name(field) if @mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(TICKET_NESTED_MODEL)
    end

  def update_itil_col_name(field)
    return unless field.saved_change_to_column_name?
    original_value = @field_data[:column_name]
    transformed_value = field.saved_changes.dig(:column_name, 1)
    @field_transform_mapper[original_value] = transformed_value # Backup for older flow
    @field_ff_transform_mapper[itil_field_mapper_key(field)][original_value] = transformed_value
  end

  def update_ticket_col_name(field)
    return unless field.saved_change_to_prefered_ff_col?
    original_value = @field_data[:prefered_ff_col]
    transformed_value = field.saved_changes.dig(:column_name, 1)
    @field_transform_mapper[original_value] = transformed_value # Backup for older flow
    @field_ff_transform_mapper[ticket_field_mapper_key(field)][original_value] = transformed_value
  end

  def update_nested_col_name(field, hash_data, id)
    @field_data = hash_data
    mod = @mod.eql?(ITIL_FIELD_MODEL) ? ITIL_NESTED_MODEL : TICKET_NESTED_MODEL
    field.send(:write_attribute, :id, @import_mapper_info[mod.to_sym][id.to_i])
    update_itil_nested_col_name(field) if @mod.eql?(ITIL_FIELD_MODEL)
    update_ticket_nested_col_name(field) if @mod.eql?(TICKET_FIELD_MODEL)
  end

  def update_itil_nested_col_name(field)
    return if field.is_default_field?
    field.send(:write_attribute, :custom_form_field_id, @import_mapper_info[ITIL_FIELD_MODEL.to_sym][@id])
    field.set_nested_column_name
    update_itil_col_name(field)
    update_record(ITIL_FIELD_MODEL, field.id, {column_name: field.column_name})
  end

  def update_ticket_nested_col_name(field)
    return if field.is_default_field?
    field.check_field_limit
    update_ticket_col_name(field)
    update_record(TICKET_NESTED_MODEL, field.id, {prefered_ff_col: field.prefered_ff_col})
  end
end
