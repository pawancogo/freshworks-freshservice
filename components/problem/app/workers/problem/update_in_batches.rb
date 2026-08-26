# frozen_string_literal: true
module Problem
  class UpdateInBatches < UpdateRecordsInBatches
    def association_name
      :problems
    end
  end
end
