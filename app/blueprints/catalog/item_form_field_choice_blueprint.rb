# frozen_string_literal: true
class Catalog::ItemFormFieldChoiceBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :value, :position, :field_id
    field :field_column_name do |choice|
      choice.fs_parent_field&.column_name
    end
    field :created_at do |choice|
      choice.fs_parent_field&.created_at
    end
    field :updated_at do |choice|
      choice.fs_parent_field&.updated_at
    end
  end

  view :config_export do
    fields :value, :editable, :dependent_ids, :custom, :internal_name, :id
  end

  view :base do
    fields :value, :id, :field_id, :position, :choice_options, :dependent_ids, :editable
    field :label do |choice, options|
      options[:field].translate_choice_value(choice_value: choice.value)
    end
  end
end
