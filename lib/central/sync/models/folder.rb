# frozen_string_literal: true

module Central
  module Sync
    module Models
      class Folder < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'solution_folders',
            updated_at: 'solution_folders'
          },
          in: {
            id: 'solution_folders'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :folders
        end
      end
    end
  end
end
