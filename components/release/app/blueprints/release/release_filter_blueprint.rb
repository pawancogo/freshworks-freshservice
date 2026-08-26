# frozen_string_literal: true
module Release
  class ReleaseFilterBlueprint < ::Itil::FilterBlueprint
    view :default_filter_view do
      field :query_hash do |obj|
        Itil::Filters::CustomReleaseFilter.default_field_filters[obj[:id].to_sym] || []
      end
    end
  end
end
