# frozen_string_literal: true
module Asset
  class ConfigItemSourceBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      field :choice_id, name: :source_id
      field :value
    end
  end
end
