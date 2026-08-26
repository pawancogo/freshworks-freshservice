# frozen_string_literal: true

module Central::Sync::Models
  class CiType < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_ci_types',
        updated_at: 'cmdb_ci_types',
      },
      in: {
        id: 'cmdb_ci_types'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :ci_types
    end
  end
end
