# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class VendorsReader < BaseReader
        def initialize
          super(endpoint: :vendors)
        end

        private

        def empty_collection
          { vendors: [] }
        end
      end
    end
  end
end
