# frozen_string_literal: true
class Helpdesk::TimeSheetFormFieldBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :label, :field_type, :position
  end

  view :private_api do
    fields :id, :name, :default, :position, :deleted, :required, :visible, :custom, :placeholder
    field :label do |obj|
      CustomTranslate.get_translated_val(obj.label)
    end
    fields :type, :fields, :field_options, :dom_type, :column_name, :choices
  end

  view :central_skeleton do
    fields :column_name, :required, :default, :name, :deleted, :parent_id, :field_options
    field :form_id do |field, _options|
      field._parent_form.id
    end
  end

  view :public_api do
    exclude :id
    field :name do |field|
      field.name.starts_with?('cf_') ? field.name[3..-1] : field.name
    end
    field :required, name: :mandatory
    field :default, name: :is_default_field
    field :choices do |field|
      field.choices.each_with_object([]) { |choice, arr| arr.push({ id: choice.id, value: choice.value }) }
    end
  end
end
