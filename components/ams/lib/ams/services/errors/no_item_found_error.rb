# frozen_string_literal: true
module Ams
  module Services
    module Errors
      # An error class depicting the scenario of forefeiting the impacted services computation
      # due to no items found having the name.
      class NoItemFoundError < StandardError
        def initialize(asset_name)
          @asset_name = asset_name
        end

        def message
          "No item found for the given asset with name #{@asset_name} "
        end

        def error_code
          Ams::Constants::AUTOMATED_MAPPING_ERRORS[:no_item]
        end
      end
    end
  end
end
