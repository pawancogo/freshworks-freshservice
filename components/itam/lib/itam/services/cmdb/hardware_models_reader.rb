# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class HardwareModelsReader < BaseReader
        def initialize
          super(endpoint: :hardware_models)
        end

        private

        def empty_collection
          { hardware_models: [] }
        end
      end
    end
  end
end
