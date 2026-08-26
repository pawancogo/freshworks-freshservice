# frozen_string_literal: true
module Problem
  class ProblemFilterBlueprint < ::Itil::FilterBlueprint
    view :default_filter_view do
      field :query_hash do |obj|
        Itil::Filters::CustomProblemFilter.default_field_filters[obj[:id].to_sym] || []
      end
    end
  end
end
