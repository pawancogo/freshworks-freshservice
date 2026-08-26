# frozen_string_literal: true
module Itam
  class SoftwareComponent
    include ActiveModel::Model
    include ActiveModel::Attributes

    attribute :id, :integer
    attribute :name, :string

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      def find(software_id)
        software_component_data = Itam::Services::Cmdb::SoftwareComponentsReader.new.find(software_id)
        return nil if software_component_data.blank?

        new(software_component_data['software'])
      end

      # Itam::SoftwareComponent.filter(filters: { id: { in: [1,2] }, 'vendor_id': { in: [3,4,5] } })
      # Itam::SoftwareComponent.filter(filters: "id IN (1,2) AND vendor_id IN (3,4,5)")
      def filter(filters = {}, page = nil, per_page = nil)
        software_components = Itam::Services::Cmdb::SoftwareComponentsReader.new.filter(filters: filters, page: page, per_page: per_page)
        return [] if software_components.blank? || software_components['software'].blank?

        software_components['software'].map { |software_component_data| new(software_component_data) }
      end
    end

    def as_json(options = {})
      attributes
    end

    def try(method)
      return nil unless respond_to?(method)
      send(method)
    end
  end
end
