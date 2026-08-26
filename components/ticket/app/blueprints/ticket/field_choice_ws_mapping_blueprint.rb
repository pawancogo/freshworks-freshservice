# frozen_string_literal: true
module Ticket
  class FieldChoiceWsMappingBlueprint < ApplicationBlueprint
    view :config_export do
      field(:workspace_api_name) { |choice| choice.workspace.api_name }
      field(:enabled_choices) { |choice| choice.enabled_picklist_api_names }
    end
  end
end
