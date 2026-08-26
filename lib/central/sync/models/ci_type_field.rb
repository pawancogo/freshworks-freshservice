# frozen_string_literal: true

module Central::Sync::Models
  class CiTypeField < Base
    attr_reader :id, :ci_type_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'cmdb_ci_type_fields',
            updated_at: 'cmdb_ci_type_fields',
        },
        in: {
            id: 'cmdb_ci_type_fields'
        },
        equals: {
            ci_type_id: 'cmdb_ci_type_fields'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
      @ci_type_id = args[:ci_type_id]
    end

    private

    def association
      :ci_type_fields
    end
  end
end
