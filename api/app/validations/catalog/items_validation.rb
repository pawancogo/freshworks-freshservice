# frozen_string_literal: true
module Catalog
  class ItemsValidation < ApiValidation
    attr_accessor :cost, :delivery_time

    validates :cost, custom_numericality: {allow_blank: true, only_integer: false, greater_than: 0, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL, force_allow_string: true }
    validates :delivery_time, custom_numericality: { allow_blank: true, only_integer: true, greater_than: 0, force_allow_string: true }

    def initialize(request_params)
      super(request_params)
    end

    def skip_hash_params_for_parameters
      ['item_mappings_attributes']
    end
  end
end
