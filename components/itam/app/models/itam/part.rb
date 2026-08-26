# frozen_string_literal: true
module Itam
  class Part
    include ::ActiveModel::Model
    include ::ActiveModel::Attributes

    attribute :part_id, :integer
    attribute :partmodel_id, :integer
    attribute :serial_no, :string
    attribute :count, :integer
    attribute :first_added, :string

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      attributes = {} if attributes.nil?
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      # Itam::Part.filter(filters: { id: { in: [1,2] }, 'model.id': { in: [3,4,5] } })
      # Itam::Part.filter(filters: "id IN (1,2) AND model.id IN (3,4,5)")
      # Itam::Part.filter(filters: { id: { in: [1,2] }, 'model.id': { in: [3,4,5] } }, include_cols: 'part_id,partmodel_id,serial_no,count,first_added')
      def filter(filters: {}, page: nil, per_page: nil, include_cols: nil)
        # Use default include_cols if not provided
        include_cols ||= available_attributes.join(',')

        parts_data = ::Itam::Services::Cmdb::PartsReader.new.filter(
          filters: filters,
          page: page,
          per_page: per_page,
          include_cols: include_cols
        )
        return [] if parts_data.blank? || parts_data['parts'].blank?

        parts_data['parts'].map { |part_data| new(part_data) }
      end

      # Returns an array of available attribute names that can be used in include_cols
      def available_attributes
        attribute_names.map(&:to_s)
      end
    end

    def id
      part_id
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
