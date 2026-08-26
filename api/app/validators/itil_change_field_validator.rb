class ItilChangeFieldValidator < CustomFieldValidator

  private

  def get_parent(values)
    if @current_field.is_default_field? #selects the default category level 0 value and assigning to ancestor
      ancestor = @custom_fields.select{ |x| x.id == @current_field.custom_form_field_id && x.field_type == "default_category"}.first
    else #custom nested fields
      ancestor = @custom_fields.detect { |x| x.id == @current_field.custom_form_field_id }
    end
    parent = @current_field.level == 2 ? ancestor : @custom_fields.detect { |x| x.custom_form_field_id == @current_field.custom_form_field_id && x.level == 2 if (nested_child? x) }
    parent && ancestor ? { name: ancestor.name, value: values.try(:[], parent.name), ancestor_value: values.try(:[], ancestor.name), required: (ancestor.required || (ancestor.required_for_closure && @closure_status)) } : {}
  end

  def validate_custom_checkbox(record, field_name)
    boolean_options = construct_options(ignore_string: :allow_string_param, attributes: field_name, rules: 'Boolean', required: @is_required)
    if @is_required
      boolean_options = boolean_options.merge(rules: true, message: :boolean_true)
    end
    DataTypeValidator.new(boolean_options).validate(record)
  end

  def required_field?(record, values)
    is_required = (@required_attribute && @current_field.send(@required_attribute.to_sym)) || (@closure_status && @current_field.required_for_closure)
    is_required ||= @parent[:required] if @parent.present? || (@closure_status)
    is_required
  end

  def nested_child? x
    (x.is_a? Itil::NestedField)? true : false
  end

  def children_set_or_blank?(record, field_name, values)
    return true if (nested_child? @current_field) && (@current_field.level == 3)

    if (nested_child? @current_field) && (@current_field.level == 2)
      children = @custom_fields.select { |x| ( (nested_child? x) && x.level==3 && x.custom_form_field_id == @current_field.custom_form_field_id ) }
    else
      children = @custom_fields.select { |x| ( (nested_child? x) && x.custom_form_field_id == @current_field.id ) }
    end
    children.each do |child|
      next if values[child.name].blank?
      record.errors.add(field_name, :conditional_not_blank, child: child.is_default_field? ? child.name : child.field_display_name)
      return true
    end
    true
  end

end
