# frozen_string_literal: true
module Itam
  class PartModel
    include ActiveModel::Model
    include ActiveModel::Attributes

    attribute :part_model_id, :integer
    attribute :name, :string

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      def find(part_model_id)
        part_model_data = Itam::Services::Cmdb::PartModelsReader.new.find(part_model_id)
        return nil if part_model_data.blank?

        new(part_model_data)
      end

      # Itam::PartModel.filter(filters: { id: { in: [1,2] }, 'vendor_id': { in: [3,4,5] } })
      # Itam::PartModel.filter(filters: "id IN (1,2) AND vendor_id IN (3,4,5)")
      def filter(filters = {}, page = nil, per_page = nil)
        part_models_data = Itam::Services::Cmdb::PartModelsReader.new.filter(filters: filters, page: page, per_page: per_page)
        return [] if part_models_data.blank? || part_models_data['part_models'].blank?
        part_models_data['part_models'].map { |part_model_data| new(part_model_data) }
      end
    end

    def id
      part_model_id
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
