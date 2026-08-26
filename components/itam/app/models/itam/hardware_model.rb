# frozen_string_literal: true
module Itam
  class HardwareModel
    include ActiveModel::Model
    include ActiveModel::Attributes

    attribute :hardware_id, :integer
    attribute :name, :string

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      def find(hardware_model_id)
        hardware_model_data = Itam::Services::Cmdb::HardwareModelsReader.new.find(hardware_model_id)
        return nil if hardware_model_data.blank?

        new(hardware_model_data)
      end

      # Itam::HardwareModel.filter(filters: { id: { in: [1,2] }, 'vendor_id': { in: [3,4,5] } })
      # Itam::HardwareModel.filter(filters: "id IN (1,2) AND vendor_id IN (3,4,5)")
      def filter(filters = {}, page = nil, per_page = nil)
        hardware_models_data = Itam::Services::Cmdb::HardwareModelsReader.new.filter(filters: filters, page: page, per_page: per_page)
        return [] if hardware_models_data.blank? || hardware_models_data['hardware_models'].blank?
        hardware_models_data['hardware_models'].map { |hardware_model_data| new(hardware_model_data) }
      end
    end

    def id
      hardware_id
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
