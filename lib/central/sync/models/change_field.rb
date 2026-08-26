# frozen_string_literal: true

module Central::Sync::Models
  class ChangeField < CustomFormField
    def association
      :change_fields
    end
  end
end
