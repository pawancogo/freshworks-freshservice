# frozen_string_literal: true

module Journeys
  module ApiHelper
    # Enum for journey request privileges
    JOURNEY_REQUEST_PRIVILEGES = {
      VIEW_JOURNEY_REQUESTS: Itil::RolesConstants::JOURNEY_REQ_OWNER_PRIVILEGES[0].to_s.upcase,
      EDIT_JOURNEY_REQUESTS: Itil::RolesConstants::JOURNEY_REQ_OWNER_PRIVILEGES[1].to_s.upcase
    }.freeze

    def self.journeys_configs
      @journeys_configs ||= YAML.load_file(Rails.root.join('config/journeys.yml'))&.deep_symbolize_keys || {}
    end

    def self.journeys_edge_domain
      journeys_configs[:domain]
    end

    # Load API endpoints from configuration file
    def self.journeys_ms_api_endpoints
      JOURNEY_API_CONFIG[:ms_api_endpoints] || {}
    end

    # Build the URL for the API request
    def self.build_url(path_name, path_params)
      endpoint = journeys_ms_api_endpoints[path_name]
      raise "Endpoint not found for #{path_name}" unless endpoint

      "http://#{journeys_edge_domain}/#{endpoint % path_params}"
    end

    # Build headers for the API request
    def self.build_client_headers
      Channel::Iam::JourneyServiceAuthenticator.new(nil).send(:build_channel_headers)
    end

    # Perform the API call
    def self.perform_api_call(path_name, path_params, payload, http_method)
      url = build_url(path_name, path_params)
      headers = build_client_headers
      Rails.logger.info("API Request: URL=#{url}, Method=#{http_method}, Headers=#{headers}, Payload=#{payload}")
      response = ServiceHelpers::ServiceClient.new(headers, payload, http_method, url, :journeys).make_request
      Rails.logger.info("API Response: Code=#{response&.code}, Body=#{response&.body}")
      response
    rescue StandardError => e
      Rails.logger.error("Error while making API request: #{e.message}")
      nil
    end

    # Parse the API response as JSON
    def self.render_response_as_json(response)
      begin
        Rails.logger.info("render_response_as_json: response=#{response}, code=#{response&.code}")
        if response&.code == 200
          parsed_response = response.body.blank? ? {} : JSON.parse(response.body)
          Rails.logger.info("Successfully parsed response: #{parsed_response}")
          return parsed_response
        end
        Rails.logger.error("Error while fetching response with status code: #{response&.code} and body: #{response&.body}")
      rescue JSON::ParserError => e
        Rails.logger.error("Error while parsing response body: #{e.message}")
      rescue => e
        Rails.logger.error("Unexpected error while parsing response: #{e.message}")
      end
      nil
    end

    # Parse the API response
    def self.parse_response(response)
      return [] if response.nil?

      JSON.parse(response.body)
    rescue JSON::ParserError => e
      Rails.logger.error("JSON parsing error while fetching journey task fields: #{e.message}")
      []
    end

    # Fetch data from the API
    def self.fetch_data(path_name, path_params, payload = {}, http_method = :get)
      response = perform_api_call(path_name, path_params, payload, http_method)
      render_response_as_json(response)
    end

    def self.fetch_journey_requests(request_ids, fetch_by_display_id = false)
      endpoint = fetch_by_display_id ? :get_journey_request_by_display_ids : :get_journey_request_by_ids
      fetch_journey_entities(
        ids: request_ids,
        endpoint: endpoint,
        entity_name: 'Journey Requests',
        response_key: 'journey_requests'
      )
    end

    # Statuses 3 = PUBLISHED, 5 = DISABLED (per channel API). Passed so configs list returns only these.
    JOURNEY_CONFIG_STATUSES = '3,5'.freeze

    def self.fetch_journey_configs(config_ids)
      fetch_journey_entities(
        ids: config_ids,
        endpoint: :get_journey_config_by_ids_and_status,
        entity_name: 'Journey Configs',
        response_key: 'journey_configs',
        extra_path_params: { statuses: JOURNEY_CONFIG_STATUSES }
      )
    end

    def self.fetch_journey_request_activities(activity_ids, latest: true)
      fetch_journey_entities(
        ids: activity_ids,
        endpoint: :get_journey_request_activity_by_ids,
        entity_name: 'Journey Request Activities',
        response_key: 'journey_request_activities',
        extra_path_params: { latest: latest.to_s }
      )
    end

    def self.fetch_journey_entities(ids:, endpoint:, entity_name:, response_key:, extra_path_params: {})
      path_params = { ids: ids }.merge(extra_path_params)
      response = perform_api_call(endpoint, path_params, {}, :get)
      Rails.logger.info "#{entity_name} from JS :: #{response}"
      parsed_response = parse_response(response)
      return [] if parsed_response.blank?

      Rails.logger.info "parsed_response #{entity_name} from JS :: #{parsed_response}"
      # Channel may return top-level key (e.g. journey_requests) or response_data with camelCase key (e.g. journeyConfigs)
      result = parsed_response[response_key].presence
      Rails.logger.info "result :: #{result}"
      unless result
        response_data = parsed_response['response_data']
        Rails.logger.info "response_data :: #{response_data}"
        result = response_data[response_key].presence || response_data[response_key.camelize(:lower)].presence if response_data.is_a?(Hash)
      end
      Rails.logger.info "result 2 :: #{result}"
      Array.wrap(result)
    end
    private_class_method :fetch_journey_entities

    def self.check_task_permission(task, check_update_permission = true, privilege = 'EDIT_JOURNEY_REQUESTS')
      raise ArgumentError, "Invalid privilege. Must be one of: #{JOURNEY_REQUEST_PRIVILEGES.values.join(', ')}" unless JOURNEY_REQUEST_PRIVILEGES.value?(privilege)
      response = perform_api_call(:verify_task_update_permission, { task_id: task.display_id, id: task.taskable_display_id, check_update_permission: check_update_permission, privilege: privilege }, {}, :get)
      response&.code == 200
    end

    def self.check_journey_request_permission(journey_id, check_view_access: true, check_edit_access: false)
      response = perform_api_call(:check_journey_request_permission, { id: journey_id, check_view_access: check_view_access, check_edit_access: check_edit_access}, {}, :get)
      response&.code == 200
    end
  end
end
