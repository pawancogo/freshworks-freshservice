# frozen_string_literal: true
module Itam
  class Vendor
    include ActiveModel::Model
    include ActiveModel::Attributes

    attribute :vendor_id, :string
    attribute :name, :string
    attribute :is_vendor, :boolean

    # Override initialize to filter out unknown attributes
    def initialize(attributes = {})
      filtered_attributes = attributes.slice(*self.class.attribute_names.map(&:to_s))
      filtered_attributes.merge!(attributes.slice(*self.class.attribute_names.map(&:to_sym)))
      super(filtered_attributes)
    end

    class << self
      def find(vendor_id)
        vendor_data = Itam::Services::Cmdb::VendorsReader.new.find(vendor_id)
        return nil if vendor_data.blank?

        new(vendor_data)
      end

      def filter(filters = {}, page = nil, per_page = nil)
        vendors_data = Itam::Services::Cmdb::VendorsReader.new.filter(filters: filters, page: page, per_page: per_page)
        return [] if vendors_data.blank? || vendors_data['vendors'].blank?
        vendors_data['vendors'].map { |vendor_data| new(vendor_data) }
      end
    end

    def id
      vendor_id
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
