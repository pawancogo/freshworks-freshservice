# frozen_string_literal: true
module Va
  module Reader
    class ItamReaderFieldsProvider < ApplicationService
      include Itam::AuthGateway::Device42Core::Constants
      include Itil::BusinessObject::BoConstants
      include Itam::Constants

      FIELD_NAME_TRANSFORMATION_SCHEMA = {
        'asset_type' => 'asset_type_id',
        'device_type' => 'device_type_id',
        'virtual_subtype' => 'virtualsubtype_id',
        'physical_subtype' => 'physicalsubtype_id',
        'asset_name' => 'name',
        'device_name' => 'name',
        'resource_name' => 'name',
      }

      def initialize(ci_category)
        @ci_category = ci_category
      end

      def call
        reader_fields = []
        begin
          raw_fields = fields_from_itam
          reader_fields = enrich_fields(raw_fields) if raw_fields.present?
        rescue => e
          Rails.logger.error "Error while fetching reader fields from itam for account_id: #{current_account.id}. Exception: #{e} - #{e.backtrace[0..10].join("\n")}"
        end
        reader_fields
      end

      private

      attr_reader :ci_category

      def fields_from_itam
        query_params = {entity: ci_category.to_s}
        response = Itam::Utils::ApiClientService.new.get(query_params, itam_fields_api_url)
        response.present? ? response["#{ci_category}_fields"] : []
      end

      def itam_fields_api_url
        ENDPOINTS.fetch(:fields) % {ws_id: Workspace.primary_workspace.display_id}
      end

      def enrich_fields(raw_fields)
        fields = [{id: :id, label: "#{ci_category.capitalize} ID", name: "id", choices: []}.merge(INVENTORY_DEFAULT_FIELDS[:id])]
        raw_fields.each do |field|
          field = field.with_indifferent_access
          next unless supported_reader_field?(field)
          field_name = field_name(field[:name])
          fields << { id: field_name.to_sym, label: field[:label], name: field_name, choices: choices_for_field(field) }.merge(INVENTORY_DEFAULT_FIELDS[field[:name].to_sym])
        end
        fields << { id: :impact, label: 'Impact', name: 'impact', choices: IMPACT_FIELD_CHOICES }.merge(INVENTORY_DEFAULT_FIELDS[:impact])
        fields
      end

      def field_name(f_name)
        FIELD_NAME_TRANSFORMATION_SCHEMA.key?(f_name) ? FIELD_NAME_TRANSFORMATION_SCHEMA[f_name] : f_name
      end

      def supported_reader_field?(field)
        SUPPORTED_READER_FIELDS_BY_CI_CATEGORY[ci_category.to_sym].include?(field[:name])
      end

      def choices_for_field(field)
        READER_FIELDS_WITH_STATIC_CHOICES.include?(field[:name]) ? field[:choices] : []
      end
    end
  end
end
