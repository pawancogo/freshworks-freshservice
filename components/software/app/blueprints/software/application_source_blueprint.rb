# frozen_string_literal: true
class Software::ApplicationSourceBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    field :choice_id, name: :source_id
    field :value
  end
end
