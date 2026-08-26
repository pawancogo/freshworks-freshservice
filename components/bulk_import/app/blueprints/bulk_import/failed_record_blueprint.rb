# frozen_string_literal: true

module BulkImport
  class FailedRecordBlueprint < ApplicationBlueprint
    view :job_status do
      field(:record_index) { |record| record.record_index }
      field :error do |record|
        {}.tap do |error_hash|
          error_hash[:code] = record.error_code if record.error_code.present?
          error_hash[:message] = record.error_message if record.error_message.present?
          error_hash[:details] = record.error_details if record.error_details.present?
        end
      end
    end
  end
end
