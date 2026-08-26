# frozen_string_literal: true
module JourneyService
  class Utils
    BATCH_SIZE = 50
    REQUEST_TIMEOUT = 10
    LOOKUP_FIELDS = [501].freeze

    class << self
      def journey_meta(search_term = nil, page = nil)
        params = search_term.present? ? { 'search_term' => CGI.unescapeHTML(RailsFullSanitizer.sanitize(search_term)) } : {}
        id_key = Account.current.esm_workflow_journeyid_migration? ? :journey_id : :id
        journeys_data = fetch_data(:journeys, params, page, :journey_type_name)
        Rails.logger.info("[JourneyService::Utils] journey_meta response: id_key=#{id_key}, types=#{journeys_data.keys rescue 'N/A'}, count=#{journeys_data.values.flatten.size rescue 0}")
        journeys_data.map do |type, journeys|
          [type.to_s, journeys.map { |journey| [journey[id_key].to_i, CGI.unescapeHTML(RailsFullSanitizer.sanitize(journey[:name].to_s))] }]
        end
      end

      def get_associated_journey_ids(ids)
        valid_ids = Array(ids).compact.reject(&:blank?)
        return [] if valid_ids.empty?

        params = { 'ids' => valid_ids.join(',') }
        journeys = fetch_data(:journeys, params, nil, nil)
        Rails.logger.info("[JourneyService::Utils] get_associated_journey_ids input=#{valid_ids}, api_response_count=#{journeys.size}, configs=#{journeys.map { |j| { id: j[:id], journey_id: j[:journey_id] } }}")
        journey_ids = journeys.filter_map { |j| j[:journey_id] }.uniq
        result = journey_ids.presence || valid_ids
        Rails.logger.info("[JourneyService::Utils] get_associated_journey_ids resolved=#{result}")
        result
      end

      # Used from Workflow::ControllerMethods#journey_metadata (activities branch).
      def activity_meta(journey_id, page = nil)
        params = journey_form_meta_request_params(journey_id)
        fetch_data(:activities, params, page).map do |activity|
          [activity[:id].to_i, CGI.unescapeHTML(RailsFullSanitizer.sanitize(activity[:name].to_s))]
        end
      end

      # Used from Workflow::ControllerMethods#journey_metadata (placeholders branch).
      def placeholder_meta(journey_id, activity_id, page = nil)
        params = journey_form_meta_request_params(journey_id).merge('activity_id' => activity_id)
        fetch_data(:placeholders, params, page).map do |placeholder|
          key = "ticket.journey_data.#{placeholder[:placeholder].to_s}"
          label = CGI.unescapeHTML(RailsFullSanitizer.sanitize(placeholder[:label].to_s))
          name  = placeholder[:name]
          next [key, label] unless Account.current.esm_jr_lookup_support?

          res = ["{{#{key}}}", label, label, name]
          next res unless placeholder[:type]&.in? LOOKUP_FIELDS

          nested = []
          nested << build_nested("#{key}_id", label, "#{name}_id", 'id_label')
          nested << build_nested("#{key}_email", label, "#{name}_email", 'email_label') if placeholder[:data_source]&.in? LookupFields::Constants::USER_LOOKUP_DATASOURCES
          res << { nested: }
        end
      end

      def associated_journey(ticket)
        return journey_from_cache(ticket) if journey_cached?(ticket)
        fetch_and_cache_journey(ticket)
      end

      def fetch_journey_field_name_for_ids(source_ids, target_ids, default_hash)
        id_key = Account.current.esm_workflow_journeyid_migration? ? :journey_id : :id
        journeys = fetch_data(:journeys, {}, nil)
        names_hash = journeys.map do |journey|
          [journey[id_key].to_s, CGI.unescapeHTML(RailsFullSanitizer.sanitize(journey[:name].to_s))]
        end.to_h
        old_name = get_array_value(names_hash, source_ids, default_hash) if source_ids
        new_name = get_array_value(names_hash, target_ids, default_hash) if target_ids
        [old_name, new_name]
      end

      def sandbox_journey_response(endpoint, body)
        JourneyService::Client.new.sandbox_journeys(endpoint, body)
      end

      private

      # Query params for activities/placeholders journey form meta (journey_metadata controller path).
      # When esm_workflow_journeyid_migration is on, the channel API expects journey_config_display_id on the query string.
      def journey_form_meta_request_params(journey_id)
        params = { 'journey_id' => journey_id }
        params['journey_config_display_id'] = journey_id if Account.current&.esm_workflow_journeyid_migration? && journey_id.present?
        params
      end

      def build_nested(key, label, name, i18n_key)
        [
            "{{#{key}}}",
            I18n.t("js_translations.workflow_lookup.reader_placeholder.#{i18n_key}", label: label),
            I18n.t("js_translations.workflow_lookup.reader_placeholder.#{i18n_key}", label: label),
            name
        ]
      end

      def get_array_value(names_hash, ids, default_hash)
        return default_hash[ids] || names_hash[ids] unless ids.is_a?(Array)
        ids.map { |id| default_hash[id].presence || names_hash[id] }
      end

      def fetch_data(endpoint, params = {}, page = nil, group_by = nil)
        page.present? ?
          fetch_page_specific_data(endpoint, page.to_i, params, group_by) :
          fetch_paginated_data(endpoint, params, group_by)
      rescue => e
        handle_error(e)
        []
      end

      def fetch_page_specific_data(endpoint, page, params = {}, group_by = nil)
        data = initialize_data_structure(group_by)
        fetch_and_process_page(endpoint, params.merge(page_params(page)), data, group_by)
        data
      end

      def fetch_paginated_data(endpoint, params = {}, group_by = nil)
        data = initialize_data_structure(group_by)
        first_page_response = fetch_and_process_page(endpoint, params.merge(page_params(1)), data, group_by)
        return data if first_page_response.nil?
        total_pages = calculate_total_pages(first_page_response.with_indifferent_access)
        return data unless total_pages > 1
        (2..total_pages).each do |page|
          fetch_and_process_page(endpoint, params.merge(page_params(page)), data, group_by)
        end
        data
      end

      def journey_from_cache(ticket)
        RequestStore.store[:wf_associated_journey_hash][ticket_cache_key(ticket)]
      end

      def journey_cached?(ticket)
        RequestStore.store[:wf_associated_journey_hash]&.key?(ticket_cache_key(ticket))
      end

      def ticket_cache_key(ticket)
        "wf_#{ticket.account_id}_#{ticket.display_id}"
      end

      def fetch_and_cache_journey(ticket)
        response = fetch_journey_response(ticket)
        return nil unless valid_journey_response?(response)
        cache_journey_response(ticket, response)
        response.with_indifferent_access
      end

      def fetch_journey_response(ticket)
        return nil unless ticket.service_request?
        request_params = { 'source' => ticket.display_id, 'canonical_name' => 'true', 'type' => TicketConstants::SERVICE_REQUEST.parameterize.underscore.upcase }
        JourneyService::Client.new.associated_journey(request_params)
      end

      def valid_journey_response?(response)
        response.present? &&
          response.respond_to?(:with_indifferent_access) &&
          response.keys.any? { |key| key.to_s.start_with?('journey') }
      end

      def cache_journey_response(ticket, response)
        journey_hash = RequestStore.store[:wf_associated_journey_hash] ||= {}
        journey_hash[ticket_cache_key(ticket)] = response
        RequestStore.store[:wf_associated_journey_hash] = journey_hash.with_indifferent_access
      end

      def initialize_data_structure(group_by)
        group_by.present? ? Hash.new { |hash, key| hash[key] = [] } : []
      end

      def page_params(page_number)
        {
          'page' => page_number,
          'per_page' => BATCH_SIZE
        }
      end

      def extract_items(response, endpoint)
        return [] unless response.respond_to?(:with_indifferent_access)
        response = response.with_indifferent_access
        case endpoint
        when :journeys then response.dig(:response_data, :journeyConfigs)
        when :activities then response.dig(:response_data, :data)
        when :placeholders then response.dig(:response_data, :data)
        else []
        end
      end

      def process_items(items, data, group_by)
        return if items.blank?
        if group_by.present?
          group_and_store_items(items, data, group_by)
        else
          data.concat(items.map(&:with_indifferent_access))
        end
      end

      def group_and_store_items(items, data, group_by)
        items.each do |item|
          item = item.with_indifferent_access
          data[item[group_by]] << item
        end
      end

      def fetch_and_process_page(endpoint, params, data, group_by)
        response = fetch_response(endpoint, params)
        return nil if invalid_response?(response)
        items = extract_items(response, endpoint)
        process_items(items, data, group_by)
        response
      end

      def fetch_response(endpoint, params)
        JourneyService::Client.new.send(
          endpoint,
          params,
          timeout: REQUEST_TIMEOUT
        )
      end

      def invalid_response?(response)
        !response.is_a?(Hash) || response.blank?
      end

      def calculate_total_pages(response)
        (response.dig(:response_data, :meta_data, :total_pages) || 1).to_i
      end

      def handle_error(error)
        Rails.logger.error("Error in journey service: #{error.message}")
        NewRelic::Agent.notice_error(error)
      end
    end
  end
end
