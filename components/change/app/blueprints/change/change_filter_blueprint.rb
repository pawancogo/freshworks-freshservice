# frozen_string_literal: true
module Change
  class ChangeFilterBlueprint < ::Itil::FilterBlueprint
    view :skeleton do
      field :advanced_query_hash do |obj|
        obj.data[:advanced_data_hash]
      end
    end

    view :default_filter_view do
      field :query_hash do |obj|
        Itil::Filters::CustomChangeFilter.default_field_filters[obj[:id].to_sym] || []
      end
    end
  end
end
