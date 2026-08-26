# frozen_string_literal: true
class Itil::ItTaskFieldChoiceBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :id, :position, :dependent_ids, :field_id
    field :field_column_name do |choice|
      # Select Module Specific Form
      Account.current.send("#{FormService::Constants::FORM_MODULES.key(choice.module_id)}_form").field_id_to_column_name[choice.field_id]
      # Account.current.send("#{Current.task_parent_mod}_form").field_id_to_column_name[choice.field_id]
    end
    field :field_name do |choice|
      Account.current.send("#{FormService::Constants::FORM_MODULES.key(choice.module_id)}_form").field_id_to_field_name[choice.field_id]
    end
    field :parent_module_type do |choice|
      FormService::Constants::IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH[choice.module_id]
    end
    field :deleted do |choice|
      choice.soft_deleted?
    end
    field :value do |choice|
      choice.soft_deleted? ? "#{choice.value} (deleted)" : choice.value
    end
    excludes :created_at, :updated_at
  end
end
