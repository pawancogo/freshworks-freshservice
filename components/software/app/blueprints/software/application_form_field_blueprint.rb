# frozen_string_literal: true
class Software::ApplicationFormFieldBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :label, :field_type, :position
  end

  view :central_skeleton do
    fields :column_name, :required, :default, :name, :deleted, :parent_id
    field :form_id do |field, _options|
      field._parent_form.id
    end
  end
end
