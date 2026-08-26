# frozen_string_literal: true
module Itam
  class Device
    include ::ActiveModel::Model
    include ::ActiveModel::Attributes

    attribute :device_id, :integer
    attribute :hardware_id, :integer
    attribute :name, :string
    attribute :type, :string
    attribute :first_added, :string

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      attributes = {} if attributes.nil?
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      # Itam::Device.filter(filters: { id: { in: [1,2] }, 'hardware.id': { in: [3,4,5] } })
      # Itam::Device.filter(filters: "id IN (1,2) AND hardware.id IN (3,4,5)")
      # Itam::Device.filter(filters: { id: { in: [1,2] }, 'hardware.id': { in: [3,4,5] } }, include_cols: 'device_id,hardware_id,name,type')
      def filter(filters: {}, page: nil, per_page: nil, include_cols: nil)
        # Use default include_cols if not provided
        include_cols ||= available_attributes.join(',')

        devices_data = ::Itam::Services::Cmdb::DevicesReader.new.filter(
          filters: filters,
          page: page,
          per_page: per_page,
          include_cols: include_cols
        )
        return [] if devices_data.blank? || devices_data['devices'].blank?
        devices_data['devices'].map { |device_data| new(device_data) }
      end

      # Returns an array of available attribute names that can be used in include_cols
      def available_attributes
        attribute_names.map(&:to_s)
      end
    end

    def id
      device_id
    end

    def as_json(_options = {})
      attributes
    end

    def try(method)
      return nil unless respond_to?(method)
      send(method)
    end
  end
end
