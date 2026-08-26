# frozen_string_literal: true
module Change
  class UpdateInBatches < UpdateRecordsInBatches
    def association_name
      :itil_changes
    end
  end
end
