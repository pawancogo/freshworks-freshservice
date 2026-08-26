# frozen_string_literal: true
module Asset
  class SourceMappingBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      field :source_id
      field :item_id, name: :config_item_id
    end
  end
end
