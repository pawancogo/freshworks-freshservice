# frozen_string_literal: true
# This service class handles Device42 global search functionality for ITAM documents
module Search
  module V2
    class GlobalDevice42SearchHandler
      include Itam::AuthGateway::Device42Core::Constants
      include Search::V2::GlobalSearchHelper

      def initialize(args = {})
        @account_id       = args[:account_id]
        @exact_match      = args[:exact_match]
        @types            = args[:types] || args[:type]
        @current_page     = args[:current_page]
        @offset           = args[:offset]
        @es_params        = args[:es_params]
        @filter_params    = args[:filter_params] || {}
        @search_total_entries = 0
      end

      def query
        begin
          search_results = make_search_call
          return {} if search_results.blank?

          device42_ids = extract_ids_from_search_results(search_results)
          return {} if device42_ids.empty?

          device42_results = fetch_device42_data(device42_ids)
          formatted_results = format_results(device42_results)
          formatted_results[:total_count] = @search_total_entries || 0
          formatted_results[:device_counts] = @device_section_counts || {}
          formatted_results
        rescue Circuitbox::OpenCircuitError, Circuitbox::ServiceFailureError, RestClient::NotFound => e
          Rails.logger.error "Device42 search exception - #{e.message} - #{e.backtrace}"
          NewRelic::Agent.notice_error(e)
          {}
        end
      end

      def specific_search
        begin
          search_types = (@types.presence || %w[device resource asset softwarecomponent businessservice applicationgroup appcomp])
          search_results = make_specific_search_call(search_types)

          device42_ids = extract_ids_from_specific_search(search_results)
          return {} if device42_ids.empty?

          device42_results = fetch_specific_device42_documents(device42_ids)

          filtered_results = filter_results_by_types(device42_results, search_types)
          filtered_results[:total_entries] = @search_total_entries
          filtered_results
        rescue Circuitbox::OpenCircuitError, Circuitbox::ServiceFailureError, RestClient::NotFound => e
          Rails.logger.error "Device42 Specific search exception - #{e.message} - #{e.backtrace}"
          NewRelic::Agent.notice_error(e)
          {}
        end
      end

      private

      def make_search_call
        request_id = SecureRandom.uuid
        payload = construct_search_payload
        search_response = SearchService::Client.new(@account_id).itam_multi_query(payload, request_id, { search_type: 'ITAM Global Search', timeout: 30 })

        return handle_empty_search_response if search_response.blank?

        search_results = search_response.records['results']
        calculate_section_counts(search_results)
        search_results
      rescue StandardError => e
        Rails.logger.error "Device42SearchHandler: Search call failed - #{e.message}"
        {}
      end

      def handle_empty_search_response
        Rails.logger.warn "Device42SearchHandler: Empty search response"
        {}
      end

      def calculate_section_counts(search_results)
        @search_total_entries = 0
        @device_section_counts = {}
        search_contexts.each do |context|
          next unless search_results[context] && search_results[context]['total']

          @search_total_entries += search_results[context]['total']
          section_key = context_to_section_key(context)
          @device_section_counts[section_key] = search_results[context]['total'] if section_key
        end
      end

      def context_to_section_key(context)
        {
          'fullTextSearchDevice' => 'devices',
          'fullTextSearchAsset' => 'assets',
          'fullTextSearchResource' => 'resources',
          'fullTextSearchSoftwareComponent' => 'softwarecomponents',
          'fullTextSearchBusinessService' => 'businessservices',
          'fullTextSearchApplicationGroup' => 'applicationgroups',
          'fullTextSearchApplicationComponent' => 'applicationcomponents'
        }[context]
      end

      def make_specific_search_call(search_types = nil)
        request_id = SecureRandom.uuid
        payload = construct_specific_search_payload(search_types)
        search_response = perform_search_request(payload, request_id)
        process_search_response(search_response)
      rescue => e
        Rails.logger.error "Device42SearchHandler: Specific search call failed - #{e.message}"
        handle_search_error
      end

      def construct_search_payload
        filter_query = build_filter_query
        search_term_query = @es_params[:search_term].present? ? "(~@all:'#{@es_params[:search_term]}' OR ~cf_text:'#{@es_params[:search_term]}')" : nil
        query_parts = [search_term_query, filter_query.presence].compact
        base_freshquery = query_parts.join(" AND ")

        query_contexts = [
          {
            'documents' => ["device"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchDevice"
          },
          {
            'documents' => ["resource"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchResource"
          },
          {
            'documents' => ["asset"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchAsset"
          },
          {
            'documents' => ["softwarecomponent"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchSoftwareComponent"
          },
          {
            'documents' => ["businessservice"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchBusinessService"
          },
          {
            'documents' => ["applicationgroup"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchApplicationGroup"
          },
          {
            'documents' => ["appcomp"],
            'context' => 'fullTextSearch',
            'params' => {},
            'freshquery' => base_freshquery,
            'tag' => "fullTextSearchApplicationComponent"
          }
        ]

        payload = {
          search_term: @es_params[:search_term].to_s,
          query_contexts: query_contexts,
          limit: @es_params[:size] || 5
        }

        payload.to_json
      end

      def construct_specific_search_payload(search_types = nil)
        documents = search_types
        filter_query = build_filter_query

        freshquery_parts = []
        freshquery_parts << "(~@all:'#{@es_params[:search_term]}' OR ~cf_text:'#{@es_params[:search_term]}')" if @es_params[:search_term].present?
        freshquery_parts << "(#{filter_query})" if filter_query.present?
        freshquery = freshquery_parts.join(' AND ')

        payload = {
          search_term: @es_params[:search_term].to_s,
          documents: documents,
          context: "fullTextSearch",
          params: {},
          per_page: @es_params[:size] || 30,
          page: @current_page || 1,
          freshquery: freshquery
        }

        payload.to_json
      end

      def build_filter_query
        return '' if @filter_params.blank?

        filter_conditions = []
        @filter_params.each do |field, value|
          next if value.blank?
          conditions = build_filter_condition(field, value)
          filter_conditions.concat(conditions)
        end

        filter_conditions.empty? ? '' : filter_conditions.join(' AND ')
      end

      def extract_ids_from_search_results(search_results)
        device42_ids = initialize_device42_ids_hash

        search_contexts.each do |tag|
          next unless search_results[tag] && search_results[tag]['results']

          search_results[tag]['results'].each do |result|
            populate_device42_id(device42_ids, result)
          end
        end
        device42_ids
      end

      def initialize_device42_ids_hash
        {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }
      end

      def extract_ids_from_specific_search(search_results)
        device42_ids = initialize_device42_ids_hash

        search_results.each do |result|
          populate_device42_id(device42_ids, result)
        end
        device42_ids
      end

      def populate_device42_id(device42_ids, result)
        case result['document']
        when 'device'
          device42_ids['devices'] << result['id']
        when 'resource'
          device42_ids['resources'] << result['id']
        when 'asset'
          device42_ids['assets'] << result['id']
        when 'softwarecomponent'
          device42_ids['softwarecomponents'] << result['id']
        when 'businessservice'
          device42_ids['businessservices'] << result['id']
        when 'applicationgroup'
          device42_ids['applicationgroups'] << result['id']
        when 'applicationcomponent', 'appcomp'
          device42_ids['applicationcomponents'] << result['id']
        end
      end

      def fetch_device42_data(device42_ids)
        query_params = build_device42_query_params(device42_ids)
        return {} if query_params.empty?

        url_with_params = query_params.present? ? "#{ENDPOINTS[:config_items]}?#{query_params.to_query}" : ENDPOINTS[:config_items]
        response = Itam::AuthGateway::Device42Core::ProxyService.new({}, url_with_params, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
        if response.code == 200
          JSON.parse(response.body)
        else
          Rails.logger.error "Device42SearchHandler: API call failed with #{response.code}: #{response.body}"
          {}
        end
      end

      def fetch_specific_device42_documents(device42_ids)
        all_results = {}

        device42_ids.each do |type, ids|
          next if ids.empty?
          query_params = build_device42_query_params_specific_search(ids, type)
          next if query_params.blank?
          endpoint_url = get_endpoint_for_type(type)
          next if endpoint_url.blank?
          url_with_params = "#{endpoint_url}?#{query_params}"
          response = Itam::AuthGateway::Device42Core::ProxyService.new({}, url_with_params, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
          if response.code == 200
            all_results[type] = JSON.parse(response.body)
          else
            Rails.logger.error "Device42SearchHandler: API call failed for #{type} with #{response.code}: #{response.body}"
            all_results[type] = {}
          end
        end

        all_results
      end

      def build_device42_query_params(device42_ids)
        params = {}
        requested_types = @types.presence || %w[device resource asset softwarecomponent businessservice applicationgroup appcomp]

        type_param_mapping.each do |type, config|
          next unless requested_types.include?(type) && device42_ids[config[:key]].any?

          params[config[:param]] = device42_ids[config[:key]].join(',')
        end
        params
      end

      def type_param_mapping
        {
          'asset' => { key: 'assets', param: :assets },
          'device' => { key: 'devices', param: :devices },
          'resource' => { key: 'resources', param: :resources },
          'softwarecomponent' => { key: 'softwarecomponents', param: :softwares },
          'businessservice' => { key: 'businessservices', param: :businessapps },
          'applicationgroup' => { key: 'applicationgroups', param: :appgroups },
          'appcomp' => { key: 'applicationcomponents', param: :appcomps }
        }
      end

      def build_device42_query_params_specific_search(ids, document_type = nil)
        return "" if ids.empty?

        query_params = build_base_filter_query(ids, document_type)
        query_params = add_sorting_to_query(query_params, document_type) if sorting_required?
        query_params
      end

      def build_base_filter_query(ids, document_type = nil)
        ids_string = ids.join(',')
        case document_type
        when 'applicationgroups'
          "appgroup_ids=#{ids_string}&allow_fetch_appgroups=true"
        else
          ids_string_encoded = ids.join('%2C')
          "filter=id%20in%20(#{ids_string_encoded})"
        end
      end

      def sorting_required?
        @es_params[:sort_by].present? && @es_params[:sort_by] != 'relevance'
      end

      def add_sorting_to_query(query_params, document_type)
        order_by = determine_order_by_field_for_sorting(document_type)

        if order_by.present?
          order_type = (@es_params[:sort_direction].presence || 'asc')
          query_params += "&order_type=#{order_type}&order_by=#{order_by}"
        end
        query_params
      end

      def determine_order_by_field_for_sorting(document_type)
        case @es_params[:sort_by]
        when 'created_at'
          case document_type
          when 'softwarecomponents', 'applicationcomponents'
            nil
          when 'businessservices', 'applicationgroups'
            'create_date'
          else
            'first_added'
          end
        when 'updated_at'
          case document_type
          when 'softwarecomponents', 'applicationcomponents'
            'last_changed'
          when 'businessservices'
            'last_modified'
          when 'applicationgroups'
            'last_processed'
          else
            'last_edited'
          end
        else
          case document_type
          when 'softwarecomponents', 'applicationcomponents'
            nil
          when 'businessservices', 'applicationgroups'
            'create_date'
          else
            'first_added'
          end
        end
      end

      def get_endpoint_for_type(type)
        case type
        when 'devices'
          ENDPOINTS[:devices]
        when 'resources'
          ENDPOINTS[:resources]
        when 'assets'
          ENDPOINTS[:assets]
        when 'softwarecomponents'
          ENDPOINTS[:software_components]
        when 'businessservices'
          ENDPOINTS[:business_services]
        when 'applicationgroups'
          ENDPOINTS[:application_groups]
        when 'applicationcomponents'
          ENDPOINTS[:application_components]
        else
          Rails.logger.warn "Device42SearchHandler: Unknown type #{type}, falling back to config_items endpoint"
          ENDPOINTS[:config_items]
        end
      end

      def format_results(device42_results)
        formatted_results = {}
        Rails.logger.error "Device42SearchHandler: API returned errors: #{device42_results['errors']}" if device42_results['errors']&.any?
        cleaned_results = device42_results.except('errors')
        formatted_results['devices'] = cleaned_results['devices'] if cleaned_results['devices'].present?
        formatted_results['resources'] = cleaned_results['resources'] if cleaned_results['resources'].present?
        formatted_results['assets'] = cleaned_results['assets'] if cleaned_results['assets'].present?
        formatted_results['softwarecomponents'] = cleaned_results['softwares'] if cleaned_results['softwares'].present?
        formatted_results['businessservices'] = cleaned_results['businessapps'] if cleaned_results['businessapps'].present?
        formatted_results['applicationgroups'] = cleaned_results['appgroups'] if cleaned_results['appgroups'].present?
        formatted_results['applicationcomponents'] = cleaned_results['appcomps'] if cleaned_results['appcomps'].present?
        formatted_results
      end

      def filter_results_by_types(device42_results, requested_types)
        filtered_results = {}
        type_mapping = {
          'device' => 'devices',
          'resource' => 'resources',
          'asset' => 'assets',
          'softwarecomponent' => 'softwarecomponents',
          'businessservice' => 'businessservices',
          'applicationgroup' => 'applicationgroups',
          'appcomp' => 'applicationcomponents'
        }
        requested_types.each do |type|
          result_key = type_mapping[type]
          next unless result_key && device42_results[result_key].present?

          case device42_results[result_key]
          when Hash
            process_hash_result_data(device42_results, filtered_results, result_key)
          when Array
            filtered_results[result_key] = device42_results[result_key]
          end
        end
        filtered_results
      end

      def process_hash_result_data(device42_results, filtered_results, result_key)
        inner_key = hash_result_inner_key(result_key)
        data = device42_results[result_key][inner_key]
        filtered_results[result_key] = data if data.present?
      end

      def hash_result_inner_key(result_key)
        {
          'softwarecomponents' => 'software',
          'resources' => 'resource',
          'businessservices' => 'businessapps',
          'applicationgroups' => 'appgroups',
          'applicationcomponents' => 'appcomps'
        }[result_key] || result_key
      end

      def perform_search_request(payload, request_id)
        SearchService::Client.new(@account_id).itam_query(payload, request_id, { search_type: 'ITAM Specific Search', timeout: 30 })
      end

      def process_search_response(search_response)
        return handle_empty_response if search_response.blank?
        extract_search_data(search_response)
      end

      def handle_empty_response
        Rails.logger.warn "Device42SearchHandler: Empty Specific search response"
        @search_total_entries = 0
        {}
      end

      def handle_search_error
        @search_total_entries = 0
        {}
      end

      def extract_search_data(search_response)
        if search_response.respond_to?(:records) && search_response.records.is_a?(Hash)
          extract_from_records(search_response.records)
        elsif search_response.is_a?(Hash)
          extract_from_hash(search_response)
        else
          extract_from_other(search_response)
        end
      end

      def extract_from_records(records)
        @search_total_entries = records['total_count'] || records['total'] || 0
        records['results'] || records
      end

      def extract_from_hash(search_response)
        @search_total_entries = search_response['total_count'] || search_response['total'] || 0
        search_response['results'] || search_response
      end

      def extract_from_other(search_response)
        @search_total_entries = search_response.is_a?(Array) ? search_response.size : 0
        search_response
      end

      def build_filter_condition(field, value)
        handler = filter_condition_handler(field.to_s)
        return [] unless handler

        handler.call(value)
      end

      def filter_condition_handler(field)
        {
          'workspace_id' => ->(val) { build_workspace_condition(val) },
          'group_id' => ->(val) { build_array_condition(val, 'group_id') },
          'agent_id' => ->(val) { build_array_condition(val, 'agent_id') },
          'department_id' => ->(val) { build_array_condition(val, 'department_id') },
          'user_id' => ->(val) { build_array_condition(val, 'user_id') },
          'usage_type' => ->(val) { build_array_condition(val, 'usage_type') },
          'ci_state' => ->(val) { build_array_condition(val, 'ci_state') },
          'vendor_resource_type' => ->(val) { build_text_condition(val, 'vendor_resource_type') },
          'type' => ->(val) { build_array_condition(val, 'type') },
          'physical_subtype' => ->(val) { build_array_condition(val, 'physicalsubtype_id') },
          'virtual_subtype' => ->(val) { build_array_condition(val, 'virtualsubtype_id') },
          'hardware_model' => ->(val) { build_array_condition(val, 'hardware_id') },
          'asset_type' => ->(val) { build_array_condition(val, 'type_id') }
        }[field]
      end

      def build_workspace_condition(value)
        return [] if value.blank?
        workspace_ids = if value.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
          User.current.user_workspaces_exclude_global(:view_ci).collect(&:display_id)
        else
          Array(value)
        end
        return [] if workspace_ids.empty?
        workspace_ids = workspace_ids.map(&:to_s)
        conditions = workspace_ids.map { |id| "workspace_id:#{id}" }
        (conditions.size == 1) ? conditions : ["(#{conditions.join(' OR ')})"]
      end

      def build_array_condition(value, field_name)
        values_array = value.is_a?(Array) ? value : value.to_s.split(',')
        conditions = values_array.filter_map { |val| "#{field_name}:#{val}" if val.present? }
        return [] if conditions.empty?
        return (conditions.size == 1) ? conditions : ["(#{conditions.join(' OR ')})"]
      end

      def build_text_condition(value, field_name)
        return [] if value.blank?
        escaped_value = value.to_s.strip
        return [] if escaped_value.empty?
        ["#{field_name}:'#{escaped_value}'"]
      end

      def user_privileged_workspaces(privilege: :view_ci, skip_check_privilege: false)
        User.current.user_workspace_display_ids_for_privileges(Array(privilege))
      end

      def search_contexts
        %w[fullTextSearchDevice fullTextSearchResource fullTextSearchAsset fullTextSearchSoftwareComponent fullTextSearchBusinessService fullTextSearchApplicationGroup fullTextSearchApplicationComponent]
      end
    end
  end
end
