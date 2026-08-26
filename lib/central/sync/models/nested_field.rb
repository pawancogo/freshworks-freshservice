# frozen_string_literal: true

module Central::Sync::Models
  class NestedField < Base
    attr_reader :id, :ci_type_field_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'cmdb_nested_fields',
            updated_at: 'cmdb_nested_fields',
        },
        in: {
            id: 'cmdb_nested_fields'
        },
        equals: {
            ci_type_field_id: 'cmdb_nested_fields'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
      @ci_type_field_id = args[:ci_type_field_id]
    end

    private

    def association
      :nested_fields
    end
  end
end
