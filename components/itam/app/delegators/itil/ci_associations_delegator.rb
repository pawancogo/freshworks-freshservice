# frozen_string_literal: true
module Itil
  class CiAssociationsDelegator < BaseDelegator
    attr_reader :asset_ids, :businessapp_ids, :resource_ids, :device_ids, :invalid_ids, :all_empty, :ci_hash
    validate :validate_ci_ids, on: [:associate, :create, :update]
    validate :validate_ci_id, on: [:disassociate, :destroy]

    include Itam::Constants

    def initialize(params)
      params = params.with_indifferent_access
      %i[asset_ids device_ids resource_ids businessapp_ids].each do |key|
        instance_variable_set("@#{key}", params[key]&.map(&:to_i)) if params[key].present?
      end
      @ci_hash = build_ci_hash_for_query
    end

    def validate_ci_ids
      fetch_config_items(ci_hash)
      return if @parsed_response.blank?
      set_response
      log_invalid_ids
    end

    def validate_ci_id
      # need to improve the error message based on the response from D42 for invalid id and access denied
      fetch_config_items(ci_hash)
      return if @parsed_response.blank?
      log_invalid_ids
      errors.add(:item_id, :invalid_item_id) if invalid_ids.present?
    end

    private

    # Build CI hash for querying D42 based on mapping configuration
    def build_ci_hash_for_query
      QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING.each_with_object({}) do |(id_field, ci_type), hash|
        value = instance_variable_get("@#{id_field}")
        hash[ci_type] = value if value.present?
      end
    end

    # Fetch configuration items from D42 using the built CI hash
    def fetch_config_items(ci_hash)
      @parsed_response = Itam::Cache::ConfigItem.fetch_data(ci_hash)
      Rails.logger.info("Parsed response from D42: #{@parsed_response}")
      return if @parsed_response.present?
      Rails.logger.error("Parsed response from D42 is blank for CI hash: #{ci_hash.inspect}")
      errors.add(:base, 'Parsed response is empty hash in the response, Something went wrong at D42')
    end

    def set_response
      @asset_ids       = fetch_ids(:assets, 'asset_id')
      @device_ids      = fetch_ids(:devices, 'device_id')
      @resource_ids    = fetch_ids(:resources, 'id')
      @businessapp_ids = fetch_ids(:business_services, 'businessapp_id')
      @all_empty = [@asset_ids, @device_ids, @resource_ids, @businessapp_ids].all?(&:empty?)
      Rails.logger.info("No valid assets/businesapps/resources/devices ID found in D42 response: #{@parsed_response}") if @all_empty
    end

    def log_invalid_ids
      @invalid_ids = @parsed_response.fetch('errors', []).group_by { |e| e['category'] }
      Rails.logger.info("Invalid IDs found in D42 response: #{invalid_ids}") if @invalid_ids.present?
    end

    def fetch_ids(key, id_key)
      Rails.logger.info("Parsed response for key '#{key}': #{@parsed_response.fetch(key, [])}")
      @parsed_response.fetch(key, []).map { |item| item[id_key] }
    end
  end
end
