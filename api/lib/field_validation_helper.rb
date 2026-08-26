module FieldValidationHelper
  include LookupFields::HandlerMethods
  ATTRS = [:current_field, :is_required, :required_attribute, :custom_fields, :current_field_defined, :attribute, :field_options]
  def reset_attr_accessors
    ATTRS.each { |var| instance_variable_set("@#{var}", nil) }
  end

  def assign_options(attribute)
    @attribute = attribute
    @validatable_custom_fields = options[attribute][:validatable_custom_fields] || []
    @required_attribute = options[attribute][:required_attribute]
    @field_options = options[attribute][:field_options]
    @lookup_source_attribute_mapping = options[attribute][:lookup_source_attribute_mapping] || {}
  end

  def proc_to_object(proc, record = nil)
    proc.respond_to?(:call) ? proc.call(record) : proc
  end

  def method_name (field = @current_field)
    method = (field.field_options['dependent'] == 'true') ? "validate_#{field.field_type}_dependent" :
      "validate_#{field.field_type}"
    method.freeze
  end
end
