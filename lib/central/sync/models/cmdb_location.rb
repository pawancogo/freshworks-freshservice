# frozen_string_literal: true

module Central::Sync::Models
  class CmdbLocation < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_locations',
        updated_at: 'cmdb_locations',
      },
      in: {
        id: 'cmdb_locations'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :cmdb_locations
    end
  end
end
