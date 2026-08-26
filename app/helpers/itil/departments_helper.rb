module Itil::DepartmentsHelper

  include ContactsCompaniesHelper

  def department_fields
    @department_form ||= current_account.department_form_from_cache
    @department_form.active_fields
  end

  def render_as_list form_builder, field
    field_name = field.name
    if field.default?
      translation_key = "itil.departments.#{field.name}"
      field_label = Itil::Department::NON_MSP_DEFAULT_FIELDS.include?(field.name) ? I18n.t(translation_key) : msp_content_change(translation_key)
    else
      field_label = field.label
    end

    field_value = field.default? ? @department.send(field_name) : custom_field_map[field_name]
    field_value = CGI.unescapeHTML(field_value) if (field_name == 'name' || field_name == 'description') && !field_value.nil?
    field_value = field.default_value if field_value.blank?
    field_dom_type = field.dom_type == "date_time" ? "date" : field.dom_type

    if form_builder.nil?
      show_field field,field_value
    else
      field_value = Time.zone.local_to_utc(field_value) if field.field_type.eql?(:custom_date_time) && field_value.present?
      UserEmailsHelper::FreshdeskDomElement.new(form_builder, :itil_department, :department_form, field, field_label, field_dom_type.to_sym,
            field.required, true, field_value, field.placeholder, field.bottom_note).construct
    end
  end

  def get_department_field_values
    field_values = []
    department_fields.each do |field|
      next if field.name == "name".freeze
      field_name = field.name
      field_value = field.default? ? @department.send(field_name) : custom_field_map[field_name]
      field_value = field.default_value if field_value.blank?
      # Change account format of date.
      field_value = field_value.to_date.strftime(Account.current.date_type(:short_day_separated)) if !field_value.blank? && field.field_type == :custom_date_time
      # Change value of checkbox from true/false to Yes/No.
      if field.type == DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox] 
        field_value = field_value == true ? "Yes" : "No"
      end

      unless field_value.blank?
        if field.default?
          translation_key = "itil.departments.#{field.name}"
          field_label = Itil::Department::NON_MSP_DEFAULT_FIELDS.include?(field_name) ? I18n.t(translation_key) : msp_content_change(translation_key)
          if Itil::Department::FIELDS_CONTAIN_EMAIL.include?(field_name)
            field_name.slice!("_name")
            email = @department.send(field_name).try(:email)
            field_values.push({label: field_label, value: field_value, :email => email})
          else
            field_values.push({label: field_label, value: (field.name == "description") ? CGI.unescapeHTML(field_value) : field_value })
          end
        elsif field.dom_type == "url"
          href_val = is_valid_url?(field_value) ? field_value : "javascript:void(0);"
          value = content_tag(:a, field_value, href: href_val, target: '_blank', class: 'dep-custom-url ellipsis', rel: "noreferrer")
          field_values.push({label: field.label, value: value })
        else
          field_values.push({label: field.label, value: field_value})
        end
      end
    end
    field_values
  end

  def departments_users
  	 @item.users
  end

  def custom_field_value(field_name)
  custom_field_map[field_name.to_s]
  end

  def custom_field_map
  @custom_field_map ||= @department.custom_field
  end

  def get_user_hash(user)
  	user ? ["{id: #{user.id}, name: '#{escape_javascript(user.name)}', email: '#{escape_javascript(user.email)}'}"].join.html_safe : []
  end

  def construct_name_mapping
    fields = []
    WorkspaceStrategies::Helpers::ExportCommonMethods.fetch('department_fields', fields)
  end

  def department_export_allowed_fields
    csv_headers = construct_name_mapping
    csv_headers.concat(current_account.department_form_from_cache.custom_fields.map { |cf_fld| {name: cf_fld.name, value: cf_fld.name, label: cf_fld.label, default_field: cf_fld.default_field?} })
    csv_headers
  end
end
