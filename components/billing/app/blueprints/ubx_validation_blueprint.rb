# frozen_string_literal: true
class UbxValidationBlueprint < ApplicationBlueprint
  view :auto_recharge_skeleton do
    field :autorecharge_enabled do |obj, _|
      obj.auto_recharge_enabled
    end

    field :auto_recharge_value do |obj, _|
      obj.recharge_quantity
    end
  end
end
