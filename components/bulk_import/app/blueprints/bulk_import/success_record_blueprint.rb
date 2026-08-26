# frozen_string_literal: true

module BulkImport
  class SuccessRecordBlueprint < ApplicationBlueprint
    view :job_status do
      field(:record_index) { |record| record.record_index }
      field(:entity_id) { |record| record.created_entity_id }
    end
  end
end
