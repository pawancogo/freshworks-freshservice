# frozen_string_literal: true
module MultiLingual
  class TranslatedValueBlueprint < ApplicationBlueprint
    view :config_export do
      fields :language, :translated_values, :outdated, :entity_type, :entity_api_name
    end
  end
end
