# frozen_string_literal: true

module Csat
  class SurveyBlueprint < ApplicationBlueprint
    view :config_export do
      fields :id, :api_name, :config, :workspace_id
    end
  end
end
