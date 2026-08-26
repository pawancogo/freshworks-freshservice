# frozen_string_literal: true
module Contract
  class InventoryService < ApplicationService
    attr_reader :result, :items
    def initialize(contract, skip_response_processing = false)
      @contract = contract
      @items = fetch_contract_items
      @result = {}
      @skip_response_processing = skip_response_processing
    end

    def call
      begin
        return if construct_query.blank?
        response = Itam::Services::Cmdb::ConfigItemsReader.new.list(construct_query.symbolize_keys!)
        process_response(response) if response.present?
      rescue => e
        Rails.logger.error("Error in Contract::Services::InventoryService#call for the account #{current_account.id}: #{e.message} | #{e.backtrace.join("\n")}")
        NewRelic::Agent.notice_error(e)
      end
      @result
    end

    def available_item_types
      fetch_contract_items.map { |item| Cmdb::ContractItem::D42_ITEM_TYPES.key(item.item_type).to_s }.uniq
    end

    private

    def construct_query
      @query ||= @items.each_with_object({}) do |item, hash|
        key = Cmdb::ContractItem::D42_ITEM_TYPES.key(item.item_type).to_s.pluralize
        if hash.key?(key)
          hash[key] << item.item_id
        else
          hash[key] = [item.item_id]
        end
      end
    end

    def fetch_contract_items
      @items ||= @contract.contract_items
                       .where(item_type: Cmdb::ContractItem::D42_ITEM_TYPES.values).select(:id, :item_type, :item_id)
    end

    def process_response(response)
      @result = @skip_response_processing ? response : { items: fetch_contract_items, records_lookup: create_records_lookup(response) }.with_indifferent_access
    end

    def deduce_required_attributes(response)
      result = {}

      # Configuration for each entity type
      entity_configs = {
        'resources' => { id_key: 'id', name_key: 'resource_name' },
        'assets' => { id_key: 'asset_id', name_key: 'name' },
        'devices' => { id_key: 'device_id', name_key: 'name' }
      }.symbolize_keys

      entity_configs.each do |entity_type, config|
        next if response[entity_type].blank?

        result[entity_type] = response[entity_type].map do |entity|
          extract_entity_attributes(entity, config)
        end
      end

      result
    end

    def extract_entity_attributes(entity, config)
      attributes = {
        id: entity[config[:id_key]],
        name: entity[config[:name_key]]
      }

      attributes[:used_by] = fetch_used_by(entity['user_id']) if entity['user_id'].present?
      attributes[:department] = fetch_department(entity['department_id']) if entity['department_id'].present?
      attributes[:impact] = transform_impact(entity['impact']) if entity['impact'].present?

      attributes
    end

    def create_records_lookup(response)
      records = deduce_required_attributes(response)
      lookup = {}
      records.each do |entity_type, entity_records|
        lookup[entity_type] = entity_records.index_by { |record| record[:id] }
      end
      lookup
    end

    def fetch_used_by(used_by_id)
      current_account.all_users.find(used_by_id).try(:name)
    end

    def fetch_department(department_id)
      current_account.departments.find(department_id).try(:name)
    end

    def transform_impact(impact)
      return impact.capitalize if impact.is_a?(String)
      Cmdb::ConfigItem.business_impact_list[impact]
    end
  end
end
