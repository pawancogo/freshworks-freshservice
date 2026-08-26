# frozen_string_literal: true

module Entity
  class EntityFormFieldBlueprint < ApplicationBlueprint
    view :private_api do
      fields :id, :name, :label, :placeholder, :default, :position, :editable, :deleted, :required, :visible, :custom, :dom_type, :type,
             :field_options, :parent_id, :regex, :hint, :column_name, :column_type_blob

      association :fields, blueprint: EntityFormFieldBlueprint, view: :private_api do |field, _options|
        field.fields.reject { |child| child.respond_to?(:deleted) && child.deleted == true }
      end
      association :choices, blueprint: EntityFieldChoiceBlueprint, view: :private_api do |field, _options|
        field.choices&.reject { |choice| choice.respond_to?(:deleted) && choice.deleted == true }
      end
    end

    view :public_api do
      fields :id, :name, :label, :placeholder, :default, :required
      field :dom_type, name: :type
      association :choices, blueprint: EntityFieldChoiceBlueprint, view: :public_api do |field, _options|
        field.choices&.reject { |choice| choice.respond_to?(:deleted) && choice.deleted == true }
      end
    end

    view :central_skeleton do
      fields :label, :field_type, :name, :column_name, :required, :default, :deleted, :parent_id, :field_options, :form_id, :position
    end
  end
end
