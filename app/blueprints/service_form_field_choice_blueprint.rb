# frozen_string_literal: true
class ServiceFormFieldChoiceBlueprint < ApplicationBlueprint
  view :config_export do
    fields :internal_name, :value, :choice_options
  end
end
