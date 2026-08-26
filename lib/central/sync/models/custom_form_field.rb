# frozen_string_literal: true

module Central::Sync::Models
  class CustomFormField < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_custom_form_fields',
        updated_at: 'itil_custom_form_fields'
      },
      in: {
        id: 'itil_custom_form_fields'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    # TODO: Need to allow default fields if any downstream service needs to sync them
    # Currently, default fields are restricted for sync worker as there are issues
    # with setting workspace context in bound_context (Refer - FS-132864)
    def query_conditions
      query = super
      query.concat(' AND ') if query.present?
      query.concat("itil_custom_form_fields.field_type NOT LIKE 'default_%'")
    end
  end
end
