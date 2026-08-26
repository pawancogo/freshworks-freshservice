# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class PartModelsReader < BaseReader
        def initialize
          super(endpoint: :part_models)
        end

        private

        def empty_collection
          { partmodels: [] }
        end
      end
    end
  end
end
