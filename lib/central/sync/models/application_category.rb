# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationCategory < Base
    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_application_categories',
        updated_at: 'cmdb_application_categories'
      },
      in: {
        id: 'cmdb_application_categories'
      }
    }.deep_freeze

    private

    def association
      :cmdb_application_categories
    end
  end
end
