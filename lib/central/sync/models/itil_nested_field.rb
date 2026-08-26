# frozen_string_literal: true

module Central::Sync::Models
  class ItilNestedField < Base
    attr_reader :id, :module_type

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_nested_fields',
        updated_at: 'itil_nested_fields'
      },
      in: {
        id: 'itil_nested_fields',
      },
      equals: {
        module_type: 'itil_nested_fields'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
      @module_type = CUSTOM_FIELD_MODULE_MAPPING[args[:module_type]]
    end

    private

    def association
      :itil_nested_fields
    end
  end
end
