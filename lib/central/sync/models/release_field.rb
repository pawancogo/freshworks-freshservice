# frozen_string_literal: true

module Central::Sync::Models
  class ReleaseField < CustomFormField
    def association
      :release_fields
    end
  end
end
