# frozen_string_literal: true

module RequesterTimeline
  module Entities
    class Journey < Base
      def batch_fetch(ids)
        response = ::Journeys::ApiHelper.fetch_data(
          :get_journey_request_by_display_ids_with_permissions, { ids: ids.join(',') }
        )
        return {} if response.blank?

        journey_type_map = build_journey_type_map(response['journey_types'])
        journey_requests = response['journey_requests'] || []

        journey_requests.each_with_object({}) do |jr, map|
          jr = jr.with_indifferent_access
          journey = ::Journey.new(jr.deep_symbolize_keys.except(:privileges))
          journey.privileges = jr[:privileges] || []
          journey.journey_type = journey_type_map[jr[:journey_type_id]]
          map[journey.display_id] = journey
        end
      end

      def accessible?(agent, journey)
        journey.privileges.to_a.include?('VIEW_JOURNEY_REQUESTS')
      end

      def display_event_type = 'journey_create'

      def build_event_data(raw_event, journey, agent)
        has_access = accessible?(agent, journey)
        build_journey_hash(journey, has_access)
      end

      def build_deleted_event_data(raw_event)
        {
          display_id: raw_event.dig(:content, :properties, :display_id),
          human_display_id: raw_event.dig(:content, :properties, :human_display_id),
          has_access: false,
          deleted: true
        }.compact
      end

      private

      def build_journey_type_map(journey_types)
        return {} if journey_types.blank?

        journey_types.index_by { |jt| jt['journey_type_id'] }
      end

      def build_journey_hash(journey, has_access)
        hash = ::Journey::JourneyBlueprint.render_as_hash(journey, view: :requester_timeline)
        hash[:has_access] = has_access
        hash[:deleted] = false
        hash[:journey_type] = journey.journey_type
        hash
      end
    end
  end
end
