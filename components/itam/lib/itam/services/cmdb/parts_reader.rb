# frozen_string_literal: true
require_relative 'base_reader'

module Itam
  module Services
    module Cmdb
      class PartsReader < BaseReader
        def initialize
          super(endpoint: :parts)
        end

        private

        def empty_collection
          { parts: [] }
        end
      end
    end
  end
end
