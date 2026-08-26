# frozen_string_literal: true

class ExtLookupFieldsController < LookupFieldsController
  include HttpProxyMethods
  include CredentialStoreHelper
  include ReadsToSlave
  include HttpProxyMethods

  ROOT_KEY = '$.'
  WILD_CARD_SELECT = '[*]'
  EXT_LOOKUP_TIMEOUT = 20

  skip_before_action :check_privilege, only: [:requested_for_test_request, :fetch_paths, :requested_for_choices]
  before_action :require_user, only: [:requested_for_test_request, :requested_for_choices]

  # End point for autocomplete search in test api - requested for config
  def requested_for_test_request
    search_results = ext_lookup_preview(params)
    render json: search_results
  end

  # Endpoint to list the json path expressions in requested for config
  def fetch_paths
    if params[:json_resp].present?
      results = json_to_paths(params[:json_resp])
    else
      results = []
    end
    render json: results
  end

  # Endpoint to search (ext)lookup choices
  def requested_for_choices
    config = catalog_item_scoper.find_by(id: params[:item_id])&.requested_for
    search_results = ext_lookup_response(config)
    render json: search_results
  end

  def process_http_request
    http_params = params.to_unsafe_h.with_indifferent_access
    args = sanitize_http_params(http_params)
    response_data = HttpRequestProxy.new.fetch(args, request)
    render json: response_data
  end

  private

  # rubocop:disable Metrics/AbcSize
  def ext_lookup_preview(args)
    begin
      root_key = params[:display_val].split(".#{WILD_CARD_SELECT}")[0]
      response = args[:json_resp]
      resolved_value = JsonPath.new("#{root_key}.[?(@.#{params[:display_val].split(".#{WILD_CARD_SELECT}.").last} =~ /#{params[:q]}.*/i )]").on(JSON.parse(response))
      mapped_choices = (resolved_value || []).each_with_object([]) do |x, arr|
        arr.push({ display_attr: JsonPath.new(params[:display_val].split(".#{WILD_CARD_SELECT}.").last).on(x).first, ext_map_attr: JsonPath.new(params[:resp_map_attr].split(".#{WILD_CARD_SELECT}.").last).on(x).first})
      end
      {results: mapped_choices}
    rescue => e
      NewRelic::Agent.notice_error(e)
      return { results: [] }
    end
  end
  # rubocop:enable Metrics/AbcSize

  def json_to_paths(args, map_path = false)
    parsed_json = JSON.parse(args)
    paths = []
    parsed_json.each_key do |key|
      paths << key_to_path(parsed_json, key)
    end
    path_exps = paths.flatten.map { |path| ROOT_KEY + path } if map_path
    path_exps = paths.flatten.map { |value| { id: value.gsub(ROOT_KEY, '').gsub(".#{WILD_CARD_SELECT}", ''), text: ROOT_KEY + value } } unless path_exps.present?
    return path_exps
  end

  # rubocop:disable Metrics/AbcSize
  def key_to_path(hash, key)
    paths_for_key = []
    value = hash[key]
    if value.respond_to?(:keys)
      value.each_key do |k|
        paths_for_key << key_to_path(value, k).map do |ktp|
          if ktp.is_a?(Array)
            ktp.collect { |val| key + '.' + val }
          else
            ktp = ktp.first unless ktp.is_a?(String)
            key + '.' + ktp
          end
        end
      end
    elsif value.respond_to?(:each_with_index) && value[0].is_a?(Hash)
      paths_for_key << json_to_paths(value[0].to_json, true).map { |j| "#{key}.#{WILD_CARD_SELECT}.#{j.gsub(ROOT_KEY, '')}" }
    elsif !value.respond_to?(:keys) && !value.respond_to?(:each_with_index)
      paths_for_key << key.to_s
    end
    paths_for_key
  end

  def ext_lookup_response(config)
    begin
      config = transform_config(config)
      return { results: User.lookup_choices_for(RailsFullSanitizer.sanitize(params[:q]), [], :all_users) } unless config.present?
      return lookup_datasource(config, RailsFullSanitizer.sanitize(params[:q])) unless config&.key?('api_config') && config['api_config'].present?
      http_params = sanitize_http_params(config['api_config'])
      root_key = http_params[:display_attr][:text].split(".#{WILD_CARD_SELECT}")[0]
      response = HttpRequestProxy.new.fetch_using_req_params(http_params,  {method: 'get'})
      resolved_value = JsonPath.new("#{root_key}.[?(@.#{http_params[:display_attr][:text].split(".#{WILD_CARD_SELECT}.").last} =~ /#{params[:q]}.*/i )]").on(JSON.parse(response[:text])) if response[:text].present? && response[:status].between?(200, 299)
      mapped_choices = (resolved_value || []).each_with_object([]) do |x, arr|
        arr.push({ display_attr: JsonPath.new(http_params[:display_attr][:text].split(".#{WILD_CARD_SELECT}.").last).on(x).first, ext_map_attr: JsonPath.new(http_params[:external_map_attr][:text].split(".#{WILD_CARD_SELECT}.").last).on(x).first, field_type: config.dig('api_config', 'fs_map_attr', 'field_type')})
      end
      return {results: mapped_choices}
    rescue => e
      NewRelic::Agent.notice_error(e)
      return {results: []}
    end
  end
  # rubocop:enable Metrics/AbcSize

  def applicable_to_workspace_condition
    {
      name: 'belongs_to_workspace_ids',
      operator: 'in',
      value: [params[:belongs_to_workspace_id] || User.current.tagged_workspace_id]
    }
  end

  def transform_config(config)
    return config unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:workspace_id_from_param?)

    if config.present?
      conditions = JSON.parse(config['conditions']) rescue []
      conditions << applicable_to_workspace_condition
      config['conditions'] = conditions.to_json
      config
    else
      { 'conditions' => [applicable_to_workspace_condition].to_json, 'data_source' => LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s }
    end
  end
end
