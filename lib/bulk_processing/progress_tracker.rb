# frozen_string_literal: true

module BulkProcessing
  class ProgressTracker
    attr_reader :progress_flag, :start_id

    def initialize(progress_flag: nil, start_id: nil)
      @progress_flag = progress_flag
      @start_id = start_id
    end

    def track_progress
      return unless progress_flag && start_id.zero?
      BaseRedis.set_key(progress_flag, true)
    end

    def complete_progress
      return unless progress_flag
      BaseRedis.del(progress_flag)
    end
  end
end
