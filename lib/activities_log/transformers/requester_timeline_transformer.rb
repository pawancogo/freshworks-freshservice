# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    class RequesterTimelineTransformer < ActivitiesLog::Transformers::ActivityTransformer
      def transform
        start_token = @response['links'].blank? ? nil : extract_start_token(@response['links'][0]['href'])
        activities = @response['data'].blank? ? [] : @response['data'].map(&:with_indifferent_access)

        return { timeline: [] } if activities.blank?

        supported = activities.select { |a| RequesterTimeline::Entities.supported?(a[:action]) }
        entity_map = batch_fetch_entities(supported)

        timeline = supported.filter_map do |raw_event|
          build_timeline_entry(raw_event, entity_map)
        end

        {
          timeline: timeline,
          next_page_token: start_token
        }
      end

      private

      def batch_fetch_entities(events)
        grouped = events.group_by { |a| RequesterTimeline::Entities.handler_for(a[:action]) }

        grouped.each_with_object({}) do |(handler_class, group_events), map|
          ids = group_events.filter_map { |e| extract_entity_id(e) }.uniq
          map[handler_class] = handler_class.new.batch_fetch(ids)
        end
      end

      def build_timeline_entry(raw_event, entity_map)
        handler_class = RequesterTimeline::Entities.handler_for(raw_event[:action])
        handler = handler_class.new
        entity = entity_map.dig(handler_class, extract_entity_id(raw_event))

        event_data = entity ? handler.build_event_data(raw_event, entity, @params_obj[:agent]) : handler.build_deleted_event_data(raw_event)

        {
          event_type: handler.display_event_type,
          event_timestamp: raw_event[:timestamp].to_s,
          event_data: event_data
        }
      end

      def extract_entity_id(raw_event)
        raw_event.dig(:content, :properties, :display_id) || raw_event.dig(:content, :properties, :id)
      end
    end
  end
end
