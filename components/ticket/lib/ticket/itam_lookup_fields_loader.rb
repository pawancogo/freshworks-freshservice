# frozen_string_literal: true

module Ticket
  module ItamLookupFieldsLoader
    extend ActiveSupport::Concern

    def load_requested_item_itam_lookup_fields_values(catalog_requested_item = nil)
      return unless Account.current.itam_powered_from_device42?
      requested_item = catalog_requested_item || @item

      catalog_item = extract_catalog_item(requested_item)
      return unless catalog_item

      itam_fields_grouped = group_itam_fields(catalog_item)
      return if itam_fields_grouped.empty?
      ci_hash = build_ci_hash(requested_item, itam_fields_grouped)
      Rails.logger.info("ci_hash = #{ci_hash}, module = itam lookup field loader lookup values, method = lookup cis, message= lookup cis #{ci_hash}")
      return if ci_hash.blank?
      Itam::Cache::ConfigItem.clear_fetched_data('itam_ci_list')
      Itam::Cache::ConfigItem.fetch_data(ci_hash)
    end

    def load_itam_lookup_field_value_from_custom_field_params(catalog_item = nil, all_lookup_fields = nil, attributes = nil)
      return unless Account.current.itam_powered_from_device42?
      ci_hash = extract_and_group_ci_ids(attributes, all_lookup_fields)
      Rails.logger.info("ci_hash = #{ci_hash}, module = itam lookup field loader validate values, method = validate cis, message= Validating cis #{ci_hash}")
      return if ci_hash.blank?
      Itam::Cache::ConfigItem.clear_fetched_data('itam_ci_list')
      Itam::Cache::ConfigItem.fetch_data(ci_hash)
    end

    private

    def extract_and_group_ci_ids(attributes, all_lookup_fields)
      ci_hash = Hash.new { |h, k| h[k] = [] }
      attributes.each do |field_name, value|
        next if value.blank?

        field = all_lookup_fields.find { |f| f.name == field_name.to_s || f.api_name == field_name.to_s }
        next unless field

        data_source = field.field_options['data_source']&.to_i
        next unless LookupFields::Constants::ITAM_LOOKUP_DATA_SOURCE_ID_TO_CI_CATEGORY.key?(data_source)

        update_ci_hash(ci_hash, data_source, value)
      end
      ci_hash.each_key { |k| ci_hash[k].uniq! }
      ci_hash
    end

    def update_ci_hash(ci_hash, data_source, value)
      key = LookupFields::Constants::ITAM_LOOKUP_DATA_SOURCE_ID_TO_CI_CATEGORY[data_source]
      normalised_value = Array(value)
                           .flat_map { |v| v.is_a?(String) ? v.split(",") : v }
                           .map(&:to_i)

      ci_hash[key].concat(normalised_value)
    end

    def extract_catalog_item(requested_item)
      return unless requested_item.respond_to?(:item) && requested_item.item.is_a?(Catalog::Item)
      requested_item.item
    end

    def group_itam_fields(catalog_item)
      catalog_item.all_lookup_fields.each_with_object(Hash.new { |h, k| h[k] = [] }) do |field, grouped|
        data_source = field.field_options['data_source']&.to_i
        grouped[data_source] << field if LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(data_source)
      end
    end

    def build_ci_hash(requested_item, itam_fields_grouped)
      msf_data = requested_item.multi_select_value&.multi_dropdown_data
      lf_data  = requested_item.lookup_field_value

      itam_fields_grouped.each_with_object(Hash.new { |h, k| h[k] = [] }) do |(data_source, fields), ci_hash|
        process_fields_for_data_source(ci_hash, data_source, fields, lf_data, msf_data)
      end
    end

    def process_fields_for_data_source(ci_hash, data_source, fields, lf_data, msf_data)
      fields.each do |field|
        value = field.lookup_field? ? lf_data&.safe_send(field.column_name) : msf_data&.dig(field.column_name)
        next if value.blank?

        update_ci_hash(ci_hash, data_source, value)
      end
      ci_hash.each_key { |k| ci_hash[k].uniq! }
    end
  end
end
