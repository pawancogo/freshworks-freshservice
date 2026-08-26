# frozen_string_literal: true
class Itil::DepartmentFieldBlueprint < ApplicationBlueprint
  view :public_api do
    exclude :id
    field :name do |obj|
      obj.name.starts_with?('cf_') ? obj.name[3..-1] : obj.name
    end
    field :label
    field :required, name: :mandatory
    field :default, name: :is_default_field
  end

  view :central_skeleton do
    fields :label, :field_type, :name, :column_name, :required, :default, :deleted, :parent_id, :field_options
    field :form_id do |field, _options|
      field._parent_form.id
    end
  end

  view :export do
    fields :name, :label, :field_type, :default, :deleted, :required, :visible
    association :choices, blueprint: Itil::DepartmentFieldChoiceBlueprint, view: :export, name: :choices
  end

  view :private_api do
    include_view :public_api
    association :choices, blueprint: Itil::DepartmentFieldChoiceBlueprint, view: :choice, name: :choices
    field :dom_type
    field :field_type, name: :type
    field :id
    field :required
    exclude :mandatory
  end
end