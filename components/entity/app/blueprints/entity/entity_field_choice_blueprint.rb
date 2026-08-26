# frozen_string_literal: true

module Entity
  class EntityFieldChoiceBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :id, :value, :position, :dependent_ids, :field_id
      field :field_column_name do |choice|
        Account.current.entity_form_from_cache.field_id_to_column_name[choice.field_id]
      end
      excludes :created_at, :updated_at
    end

    view :private_api do
      fields :id, :type, :internal_name, :value, :position, :custom, :dependent_ids, :choice_options, :field_id
    end

    view :public_api do
      fields :value, :custom, :field_id
      excludes :field_column_name, :dependent_ids, :position
    end
  end
end
