
# frozen_string_literal: true

module Central::Sync::Models
  class Status < Base
    attr_reader :custom_field_type, :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_statuses',
        updated_at: 'itil_statuses'
      },
      in: {
        id: 'itil_statuses'
      },
      equals: {
        custom_field_type: 'itil_statuses'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
      @custom_field_type = CUSTOM_FIELD_MODULE_MAPPING[args[:module_type]]
    end

    private

    def association
      :itil_statuses
    end
  end
end
