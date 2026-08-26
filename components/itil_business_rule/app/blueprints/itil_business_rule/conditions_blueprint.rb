# frozen_string_literal: true

module ItilBusinessRule
  class ConditionsBlueprint < ApplicationBlueprint
    view :condition_data do
      association :all, blueprint: ItilBusinessRule::ConditionsBlueprint, view: :conditions, if: -> (_field_name, obj, _options) { obj[:all].present? }
      association :any, blueprint: ItilBusinessRule::ConditionsBlueprint, view: :conditions, if: -> (_field_name, obj, _options) { obj[:any].present? }
    end

    view :conditions do
      fields :name, :value, :operator, :evaluate_on
    end
  end
end
