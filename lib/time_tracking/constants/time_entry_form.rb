# frozen_string_literal: true

module TimeTracking
  module Constants
    module TimeEntryForm
      include TimeTracking::Constants::Base

      TIME_ENTRY_FORM_REST_API = {
        index: {
          method: 'get',
          rest_url: 'time-entry-fields'
        },
        update: {
          method: 'put',
          rest_url: 'time-entry-fields'
        }
      }

      # UI form fields
      ESM_FORM_FIELDS = %i(workable_id user_id time_spent billable executed_at note)
      MSP_FORM_FIELDS = ESM_FORM_FIELDS + %i(end_time work_type)

      # Field keys needed from LEGO response - used in transformation.
      PUBLIC_FIELD_KEYS = %i(created_at updated_at field_type mandatory is_default_field)
      PRIVATE_FIELD_KEYS = %i(id deleted required visible custom placeholder type fields field_options dom_type column_name)
      COMMON_FIELD_KEYS = %i(label position name choices default)
      LEGO_DROP_DOWN_FIELD_TYPE = 'DROPDOWN'
      DROP_DOWN_FIELD = 1003
      DEFAULT_FIELD_CHOICES = ['Remote Support', 'Onsite'].freeze
    end
  end
end
