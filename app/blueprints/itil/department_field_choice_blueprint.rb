# frozen_string_literal: true
module Itil
  class DepartmentFieldChoiceBlueprint < ApplicationBlueprint
    view :export do
      fields :internal_name, :value
    end

    view :choice do
      fields :id, :internal_name, :value
    end
  end
end
