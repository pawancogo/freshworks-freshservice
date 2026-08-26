# frozen_string_literal: true
module Users
  module CloudSync
    module Constants
      VALID_FRESHSERVICE_FIELDS = %i[first_name last_name email mobile phone
            job_title address location_id description external_id secondary_emails department_id].freeze

      TRANSFORMABLE_NAME_FIELDS = {
        location_id: -> { Account.current.cmdb_locations },
        department_id: -> { Account.current.departments }
      }.freeze

      APP_GROUP_MAPPING = {
        JUMPCLOUD: {name: 'Jumpcloud Users', description: 'Users Created via Jumpcloud Integrations are added here'}
      }
    end
  end
end
