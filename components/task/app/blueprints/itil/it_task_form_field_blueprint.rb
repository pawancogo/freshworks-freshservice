# frozen_string_literal: true
class Itil::ItTaskFormFieldBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :label, :field_type, :position
  end

  view :private_api do
    fields :id, :name, :default, :position, :deleted, :required, :visible, :placeholder
    field(:label) { |obj, _options| CustomTranslate.get_translated_val(obj.label) }
    fields :type, :fields, :dom_type, :column_name
    field :field_options do |field, _options|
      field.field_options_for_api(strip: false, include_expression_details: true)
    end
    field :choices do |field, _options|
      field.include_deleted_choices?(_options) ? field.choices : field.choices.select { |ch| ch.active? }
    end
  end

  view :central_skeleton do
    fields :column_name, :required, :default, :name, :deleted, :parent_id, :field_options, :visible
    field :form_id do |field, _options|
      field._parent_form.id
    end
    field :parent_module_type do |fld, _options|
      FormService::Constants::IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH[fld._parent_form.module_id]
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
      field.choices.each_with_object([]) { |choice, arr| arr.push({ id: choice.id, value: choice.value }) if choice.active? }
    end
  end
end
