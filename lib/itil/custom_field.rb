module Itil::CustomField

  include Itil::ModelMethods
  include Itil::LookupMethods

  ITIL_NESTED_FIELD_ACCESSIBLE_KEYS = [
    :custom_form_field_id, :name, :label, :description, :column_name, :level,
    :deleted, :module_type, :workspace_id, :api_name, :title, :created_by, :updated_by
  ]

  DUAL_WRITES_ITIL_NESTED_FIELD_ACCESSIBLE_KEYS = [:virtual_id] | ITIL_NESTED_FIELD_ACCESSIBLE_KEYS

  ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS = [
    :name, :label, :description, :active, :field_type, :column_name, :position, :required,
    :required_for_closure, :field_options, :api_name, :created_by, :updated_by, :deleted, :workspace_id, :state,
    :choices, :prefered_col_name, :title, :formatted_nested_choices, :api_nested_choices, :ws_field_mappings_attributes, :itil_statuses_attributes, :picklist_values_attributes, :nested_fields_attributes,
    :field_choice_ws_mappings_attributes, :workspace_field_mappings_attributes
  ]

  DUAL_WRITES_ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS = [:virtual_id] | ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS

	def custom_fields_hash
  	   @custom_fields ||= customfield_values
   end

   def custom_field_columns_hash
      @field_columns ||= custom_field_columns
   end

  def assign_customfield_values(args_hash, parent = nil)
    unless args_hash.is_a? Hash
      raise ArgumentError, "Method argument must be a hash"
    end
    begin
      @parent_obj = parent
      valid_fields_hash(args_hash).each do |name, value|
        set_value(name, value)
        parent.multi_select_fields = @msf_data if @msf_data && parent.is_a?(Itil::Change)
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end

	def set_customfield_value field, value
		if field
        value = nil if value.blank?
   	  	@custom_fields = nil
        self.send("#{field}=", value)
		else
   	  	raise ArgumentError, "Alias: #{field} not found in mapping"
		end
	end
  
	def customfield_values
    {}.tap do |hsh|
      custom_field_names_hash.each do |name|
        next if (name.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']) || name.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup'])) && is_a?(Itil::ChangeCustField)
        field = get_custom_field(name)
        hsh[name] = get_customfield_value(field)
        hsh
      end
    end
  end

  def custom_field_columns
    scoper(workspace).each_with_object({}) do |field, hash|
      hash[field.name] = field.column_name if field.column_name.present?
      if field.field_type.to_sym == :nested_field
        field.nested_fields.each do |nested_field|
          hash[nested_field.name] = nested_field.column_name
        end
      end
    end || {}
  end

  def get_customfield_value(field)
    if field&.global_field?
      safe_send(module_type).additional_data&.safe_send(field.column_name)
    elsif field&.column_name.present?
      safe_send(field.column_name)
    else
      raise ArgumentError, "Alias #{field} Not Found"
    end
  end

  def custom_field_names_hash
    @field_names ||= custom_field_names
  end

  def custom_field_names
    fields = scoper(workspace).map do |field|
      if field.field_type.to_sym == :nested_field
        [field.name, field.nested_fields.map(&:name)]
      elsif !(field.is_default_field? || (field.is_a?(Itil::ChangeField) && field.content_field?))
        field.name
      end
    end
    fields.flatten.compact
	end

	def custom_field_attribute (attribute, args, parent = nil)
		return custom_fields_hash[attribute.to_s] unless attribute.to_s.include?("=")
		args = args.first if !args.blank? && args.is_a?(Array)
    set_value(attribute.to_s.chomp("="), args)
    parent.multi_select_fields = @msf_data if @msf_data && parent.is_a?(Itil::Change)
	end

  # Added for itil custom reports
  def custom_field_column_names_vs_values
    scoper(workspace).each_with_object({}) do |field, hash|
      field_type = field.field_type.to_sym
      if field_type == :custom_dropdown
        hash[field.column_name] = get_customfield_value(field)
      elsif field_type == :nested_field
        hash[field.column_name] = get_customfield_value(field)
        field.nested_fields.each do |nested_field|
          hash[nested_field.column_name] = get_customfield_value(nested_field)
        end
      elsif field_type != :custom_text and field_type != :custom_paragraph
        hash[field.column_name] = get_customfield_value(field) if field.column_name.present?
      end
    end || {}
  end

  def set_additional_data(field, value)
    parent_obj.build_additional_data if parent_obj.additional_data.blank?
    value = nil if value.blank?
    parent_obj.additional_data.safe_send("#{field.column_name}=", value)
  end

  private

  def set_value(name, value)
    field = get_custom_field(name)
    return if field.blank?
    if field.is_a?(Itil::ChangeField) && field.all_multi_select_field?
      set_msf_value(name.to_s, value)
    elsif (field.is_a?(Itil::ChangeField) && field.lookup_field?) || field.global_field?
      set_additional_data(field, value)
    else
      field_col_name = custom_field_columns_hash[name]
      set_customfield_value(field_col_name, value)
    end
  end

  def set_msf_value(field_name, field_value)
    @msf_data ||= {}
    @msf_data[field_name] = field_value
  end

  def workspace
    parent_obj&.workspace
  end

  def parent_obj
    @parent_obj || safe_send(module_type)
  end

  def get_custom_field(field_name)
    workspace.safe_send("memoized_all_#{module_type}_fields_by_name")[field_name.to_s]
  end
end
