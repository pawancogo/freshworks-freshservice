# frozen_string_literal: true

module Central::Sync::Models
  class Application < Base
    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_applications',
        updated_at: 'cmdb_applications'
      },
      in: {
        id: 'cmdb_applications'
      }
    }.deep_freeze

    private

    def scoper
      super.unscope(where: :deleted)
    end

    def association
      :cmdb_applications
    end
  end
end
