# frozen_string_literal: true
module ReferenceForm
  class ChoiceBlueprint < ApplicationBlueprint
    view :field_choices do
      fields :id, :position, :value, :dependent_ids
    end

    view :link_hash do
      fields :value, :editable, :dependent_ids, :custom, :id, :position
    end
  end
end
