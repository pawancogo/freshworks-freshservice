# frozen_string_literal: true

module Journeys
  class JourneyService
    def journey_request_objects_response(ids, fetch_by_display_id: false)
      build_objects_from_response(
        ::Journeys::ApiHelper.fetch_journey_requests(ids.join(','), fetch_by_display_id),
        Journey
      )
    end

    def journey_config_objects_response(ids)
      build_objects_from_response(
        ::Journeys::ApiHelper.fetch_journey_configs(ids.join(',')),
        JourneyConfig
      )
    end

    def journey_request_activity_objects_response(ids, latest: true)
      build_objects_from_response(
        ::Journeys::ApiHelper.fetch_journey_request_activities(ids.join(','), latest: latest),
        JourneyRequestActivity
      )
    end

    def get_journey_request_by_display_id(journey_request_display_id)
      # having this standalone method instead of journey_request_objects_response as this will only return one journey request
      handle_journey_service_call do
        ::Journeys::ApiHelper.fetch_data(:get_journey_request_by_display_ids, {ids: journey_request_display_id})
      end
    end

    def get_journey_request_by_id(journey_request_id)
      # having this standalone method instead of journey_request_objects_response as this will only return one journey request
      handle_journey_service_call do
        ::Journeys::ApiHelper.fetch_data(:get_journey_request_by_ids, {ids: journey_request_id})
      end
    end

    def get_journey_types
      handle_journey_service_call do
        ::Journeys::ApiHelper.fetch_data(:journey_types, { has_journeys: true })
      end
    end

    def get_jny_activity_types
      handle_journey_service_call do
        ::Journeys::ApiHelper.fetch_data(:journey_activity_types, { has_journeys: true })
      end
    end

    def get_journey_data_response(ticket_id)
      begin
        response = ::Journeys::ApiHelper.perform_api_call(:get_journey_data, { source_id: ticket_id }, {}, :get)
        return nil unless response&.code == 200
        ::Journeys::ApiHelper.parse_response(response) || []
      rescue => e
        Rails.logger.error "Journey Service exception - #{e.message} - #{e.backtrace.join("\n")}"
        NewRelic::Agent.notice_error(e)
        []
      end
    end

    private

    def build_objects_from_response(data, model_class)
      data = Array(data)
      return [] if data.blank?

      data.filter_map do |item|
        next item if item.is_a?(model_class)
        attrs = item.is_a?(Hash) ? item.deep_symbolize_keys : {}
        model_class.new(attrs)
      end
    end

    def handle_journey_service_call
      response = yield
      response || []
    rescue => e
      Rails.logger.error "Journey Service exception - #{e.message} - #{e.backtrace.join("\n")}"
      NewRelic::Agent.notice_error(e)
      []
    end
  end
end
