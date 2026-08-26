# frozen_string_literal: true
class Software::ApplicationFormFieldChoiceBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :id, :value, :position, :dependent_ids, :field_id
    field :field_column_name do |choice|
      Account.current.cmdb_application_form.field_id_to_column_name[choice.field_id]
    end
    excludes :created_at, :updated_at
  end
end
