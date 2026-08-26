# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationSource < Source
    private

    def association
      :cmdb_application_sources
    end
  end
end
