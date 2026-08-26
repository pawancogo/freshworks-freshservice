# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationUserSource < Source
    private

    def association
      :cmdb_application_user_sources
    end
  end
end
