module DepartmentFieldsHelper

  def department_fields_as_json(fields)
    fields.map do |field|
      self_json = field.as_json
      self_json[:field_type] = field.field_type
      self_json[:dom_type] = field.dom_type
      self_json[:admin_choices] = field.admin_choices
      self_json[:required_for_agent] = field.required
      self_json[:action] = field.action
      if field.default?
        translation_key = Itil::Department::NON_MSP_DEFAULT_FIELDS.include?(field.name) ? "itil.departments.#{field.name}" : "itil.departments.#{field.name}_msp"
        self_json[:label] =  I18n.t(translation_key)
      end
      self_json.delete("choices".freeze)
      self_json
    end.to_json
  end

  def department_cf_params options = {}
    {
     :field_options => options[:field_options] || nil,
     :type=> options[:type], 
     :field_type=> options[:field_type], 
     :label=> options[:label], 
     :label_in_portal=> options[:label_in_portal] || options[:label], 
     :required_for_agent=> options[:required_for_agent] || false, 
     :visible_in_portal=> options[:visible_in_portal] || true, 
     :editable_in_portal=> options[:editable_in_portal] || true, 
     :required_in_portal=> options[:required_in_portal] || false, 
     :editable_in_signup=> options[:editable_in_signup] || false,
     :id=>nil, :custom_field_choices_attributes => options[:custom_field_choices_attributes] || [], :position=>rand(15..1000)
   }
 end

 def html_amp_sanitize(value)
   value = Helpdesk::HtmlSanitizer.clean_html_entities(value)
   value = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value))
   Helpdesk::HtmlSanitizer.handle_amp_values(value)
 end
end