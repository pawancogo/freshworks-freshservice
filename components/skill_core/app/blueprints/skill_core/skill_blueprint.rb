# frozen_string_literal: true
module SkillCore
  class SkillBlueprint < ApplicationBlueprint
    view :show do
      fields :id, :intent, :entities, :name
    end

    view :associated_skeleton do
      fields :name, :intent, :entities
    end
  end
end
