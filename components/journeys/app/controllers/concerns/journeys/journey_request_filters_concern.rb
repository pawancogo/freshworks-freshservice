# frozen_string_literal: true
module Journeys
  module JourneyRequestFiltersConcern
    extend ActiveSupport::Concern

    included do
      def star
        ids = current_user.send(starred_filter_name)
        save_starred_filter(ids) unless ids.include?(@item[:id])
        @response_data = { starred_journey_request_filters: current_user.send(starred_filter_name) }
        render '/response'
      end

      def unstar
        ids = current_user.send(starred_filter_name)
        if ids.include?(@item[:id])
          ids.delete(@item[:id])
          save_starred_filter(ids)
        end
        @response_data = { starred_journey_request_filters: current_user.send(starred_filter_name) }
        render '/response'
      end

      def save_starred_filter(ids)
        current_user.send("#{starred_filter_name}=", (current_action?('star') ? ids << @item[:id] : ids) & (scoper.ids + journeys_filter_class.default_views.map { |df| df[:id] }))
        current_user.update_columns(preferences: current_user.preferences)
      end
    end
  end
end
