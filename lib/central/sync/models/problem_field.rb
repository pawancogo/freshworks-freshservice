# frozen_string_literal: true

module Central::Sync::Models
  class ProblemField < CustomFormField
    def association
      :problem_fields
    end
  end
end
