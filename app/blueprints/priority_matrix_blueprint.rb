# frozen_string_literal: true

class PriorityMatrixBlueprint < ApplicationBlueprint
  view :basic do
    fields :priority_values, :enabled, :created_at, :updated_at, :workspace_id
  end
end
