# frozen_string_literal: true
module TimeOff
  class UpdateAvailabilityValidator
    def self.validate!(time_off_id:, type:, version:)
      raise ArgumentError, 'time_off_id must be an Integer' unless time_off_id.is_a?(Integer)
      raise ArgumentError, 'type must be a String' unless type.is_a?(String)
      raise ArgumentError, 'version must be a Integer' unless version.is_a?(Integer)
    end
  end
end
