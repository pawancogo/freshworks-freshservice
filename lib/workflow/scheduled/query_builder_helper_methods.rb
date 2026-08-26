# frozen_string_literal: true
module Workflow::Scheduled::QueryBuilderHelperMethods
  def subject_or_description_column?(attr)
    'subject_or_description'.eql?(attr)
  end

  def subject_or_description_column
    ["#{class_name.table_name}.subject", description_column]
  end

  def description_column
    "#{class_name.model_name.singular}_bodies.description"
  end

  def description_column?(attr)
    'description'.eql?(attr)
  end

  def department_column
    "#{class_name.table_name}.department_id" # For problem, change, release, assets.
  end

  def department_id?(attr)
    'department_id'.eql?(attr)
  end

  def state_column?(attr)
    state_class_name.column_names.include?(attr)
  end

  def state_column(attr)
    "#{state_class_name.table_name}.#{attr}"
  end

  # multiselect has been implemented only for tickets & changes as of now.
  def multiselect_column?(attr)
    Account.current.safe_send("memoized_all_#{module_type}_multi_select_fields").map { |_key, value| value.prefered_ff_col }.include?(key)
  end

  def multiselect_column(attr)
    return "#{class_name.table_name.singularize}_ms_values.multi_dropdown_data"
  end

  def custom_field_column_name(attr)
    col_name = custom_field_cache.detect { |f| f.name == attr }&.column_name
    raise 'Not Implemented' if col_name.blank?
    "#{custom_field_class.table_name}.#{col_name}"
  end

  def custom_field_cache
    Workspace.current.safe_send("#{module_type}_fields_from_cache")
  end
end
