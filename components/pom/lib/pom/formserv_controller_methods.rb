# frozen_string_literal: true

module Pom::FormservControllerMethods
  def retrieve_parsed_params(field_params, form_options, class_name)
    form_params = {}
    form_params[:fields] = field_params.delete_if { |field| field["id"].nil? && field["action"] == "delete" }

    form_params[:fields].each.with_index(1) do |field_param, i|
      field_param.symbolize_keys!
      if field_param[:id].nil?
        field_param[:name] = nil
      end
      set_field_type(field_param)
      if field_param[:type] == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph] || field_param[:type] == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] || field_param[:type] == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url]
        field_param[:column_type_blob] = true
      end
      process_field_options(field_param)
      field_param[:label] = RailsFullSanitizer.sanitize(field_param[:label])
      field_param[:placeholder] = RailsFullSanitizer.sanitize(field_param[:placeholder]) if field_param[:placeholder].present?
      update_position(field_param, i)
      customize_param field_param unless class_name.eql?(Pom::PurchaseOrderFormField)
      # Handling the deleted fields.
      handle_delete(field_param)
    end
    process_form_options(form_params, form_options)
    form_params
  end

  def set_field_type(field_param)
    if default_field_labels.include?(field_param[:label])
      field_param[:deleted] = false # we are not allowing to delete default fields
      field_param[:action] = 'update'
      if field_param[:id].nil? && field_param[:name].nil?
        temp = field_param[:label]
        field_param[:name] = temp.strip.gsub(/[[:space:]]/, '_').downcase
      end
    else
      field_param[:default] = false
      field_param[:custom] = true
    end
  end

  def update_position(field_param, position)
    return if !(field_param[:position].blank? || field_param[:position] != position)
    field_param[:position] = position
    field_param[:action] ||= 'update'
  end

  def process_field_options(field_param)
    return if !(field_param[:field_options].nil? || field_param[:field_options]['pdf'].nil?)
    # `export to pdf` option will be enabled for all fields unless the user disables it
    field_param[:field_options] = {pdf: true}
  end

  def process_form_options(form_params, form_options)
    form_params[:form_options] = Account.current.purchase_order_form.form_options.merge(form_options)
  end

  def handle_delete(field_param)
    return if !(field_param[:action] == 'delete')
    field_param[:deleted] = true
    field_param[:field_class] = "delete-#{field_param[:id]}"
  end

  def customize_param field_param
    # To relax uniqueness across sections, mapping the field to the parent section scope.
    field_param[:field_class] = @form.name.to_s
  end
end

