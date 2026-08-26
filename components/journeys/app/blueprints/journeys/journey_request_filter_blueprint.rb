# frozen_string_literal: true
module Journeys
  class JourneyRequestFilterBlueprint < ApplicationBlueprint
    view :basic do
      field :id
      field :name do |obj|
        CGI.unescapeHTML(obj[:name])
      end
    end

    view :skeleton do
      field :default do |_obj|
        false
      end
      field :name do |obj|
        CGI.unescapeHTML(obj.name)
      end
      field :visibility do |object|
        object.accessible&.visibility
      end

      field :user_id do |object|
        object.accessible&.user_id
      end

      field :query_hash do |obj|
        obj.data[:data_hash]
      end
      field :order_by do |obj|
        obj.data[:wf_order]
      end
      field :order_type do |obj|
        obj.data[:wf_order_type]
      end
      field :per_page do |obj|
        obj.data[:wf_per_page]
      end
    end

    view :default_filter_view do
      include_view :basic
      field :default
      field :query_hash do |obj|
        filter_id = obj[:id].to_sym
        Journeys::Filters::CustomJourneyRequestFilter.get_query_hash(filter_id) ||
          Journeys::Filter.default_query_hash_for(filter_id)
      end
    end
  end
end
