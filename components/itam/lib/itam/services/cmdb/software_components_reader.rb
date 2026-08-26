# frozen_string_literal: true

module Itam
  module Services
    module Cmdb
      class SoftwareComponentsReader < BaseReader
        def initialize
          super(endpoint: :software_components)
        end

        private

        def empty_collection
          { software: [] }
        end
      end
    end
  end
end
