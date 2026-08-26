# frozen_string_literal: true

module Export::CustomReports::AttributeMapper
  class AnalyticsResourceAttributes
    private_class_method :new

    def self.instance
      @instance = new if @instance.nil?
      @instance
    end

    def initialize
      super
      fetch_resource_ids
      construct_module_attribute_map
      @resource_attributes_map[:application_attributes] = fetch_application_attributes.deep_freeze
    end

    def get_application_attributes
      @resource_attributes_map[:application_attributes]
    end

    def resource_attributes(resource_id)
      attributes = @resource_attributes_map[resource_id]
      attributes['attributes']
    end

    def association_attributes(resource_id)
      attributes = @resource_attributes_map[resource_id]
      attributes['associations']
    end

    def fetch_application_attributes
      Export::CustomReports::Helpers::AnalyticsRequestHelper.fetch_analytics_application_attributes
    end

    def fetch_resource_label(resource_id)
      @resource_id_map[resource_id]
    end

    def fetch_resource_id(resource_label)
      @resource_label_map ||= @resource_id_map.invert
      @resource_label_map[resource_label]
    end

    def add_resource(resource_id)
      attributes = Export::CustomReports::Helpers::AnalyticsRequestHelper.fetch_analytics_resource_metas(nil, resource_id)
      @resource_id_map[attributes['resourceId']] = attributes['physicalTableName']
      attributes['attributes'].deep_freeze if attributes['attributes'].present?
      attributes['associations'].deep_freeze if attributes['associations'].present?
      @resource_attributes_map[attributes['physicalTableName']] = attributes.deep_freeze
    end

    private

    def fetch_resource_ids
      @resource_ids = Export::CustomReports::Helpers::AnalyticsRequestHelper.fetch_analytics_resource_metas
    end

    def construct_module_attribute_map
      @resource_attributes_map = {}
      @resource_id_map = {}
      @resource_ids.each do |id|
        add_resource(id)
      end
    end
  end
end
