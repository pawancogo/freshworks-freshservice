# frozen_string_literal: true

module Policy
  module Xla
    # API contract for the live XLA score endpoint.
    class LiveScoreBlueprint < ApplicationBlueprint
      view :live_score_metrics do
        field :xla_score
        field :xla_score_level
        field :xla_score_calculation_due_by

        ::XlaConstants::THEMES.each do |theme|
          field theme
        end

        field :detailed_parameters, if: ->(obj, options) { options[:detailed_view].present? && obj.detailed_parameters }
        field :protips_sub_attributes, if: ->(obj, options) { options[:detailed_view].present? && obj.protips_sub_attributes }
      end
    end
  end
end
