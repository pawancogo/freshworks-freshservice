# frozen_string_literal: true
module Ams
  module Services
    module Errors
      # An error class depicting the scenario of forefeiting the impacted services computation
      # due to Multiple items having the same name.
      class SameNamedItemsError < StandardError
        def initialize(asset_name)
          @asset_name = asset_name
        end

        def message
          "unable to find impacted Services for the given asset with name #{@asset_name} due to multiple items found in inventory with same name"
        end

        def error_code
          Ams::Constants::AUTOMATED_MAPPING_ERRORS[:multiple_assets]
        end
      end
    end
  end
end
