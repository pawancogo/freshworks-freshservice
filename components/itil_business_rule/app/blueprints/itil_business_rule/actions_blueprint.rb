# frozen_string_literal: true

module ItilBusinessRule
  class ActionsBlueprint < ApplicationBlueprint
    view :actions do
      fields :name, :property
      field :execute_on
      field :values, if: ->(obj, _options) { obj.key?(:values) }
    end

    view :action_data do
      association :action, blueprint: ItilBusinessRule::ActionsBlueprint, view: :actions, default: []
    end
  end
end
