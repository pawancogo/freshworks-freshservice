# frozen_string_literal: true
module Ticket
  class FieldWsMappingBlueprint < ApplicationBlueprint
    view :config_export do
      field :position
      field(:workspace_api_name) { |m| m.workspace.api_name }
    end
  end
end
