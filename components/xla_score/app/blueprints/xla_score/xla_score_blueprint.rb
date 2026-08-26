# frozen_string_literal: true

module XlaScore
  class XlaScoreBlueprint < ApplicationBlueprint
    view :score_level do
      field :xla_score_levels do |obj|
        obj[:xla_score_levels]
      end
    end

    view :score_level_settings do
      fields :xla_score_levels, :created_at, :updated_at
    end
  end
end
