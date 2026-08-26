# frozen_string_literal: true
module AgentAvailability
  class ShardJobProcessor
    AVAILABILITY_JOB_TYPES = %i[on off].freeze

    attr_reader :shard, :time_score, :time, :job_tracker

    def initialize(shard:, time_score:, time:, job_tracker: JobStatusTracker)
      @shard = shard
      @time_score = time_score
      @time = time
      @job_tracker = job_tracker
    end

    def call
      return if job_tracker.shard_already_processed?(time_score, shard)

      AVAILABILITY_JOB_TYPES.each do |job_type|
        enqueue_account_job_worker(:workday, job_type)
        enqueue_account_job_worker(:holiday, job_type) if near_day_boundary_in_any_timezone?
      end

      job_tracker.mark_shard_as_processed(time_score, shard)
    end

    private

    def enqueue_account_job_worker(day_type, job_type)
      GlobalSidekiqWorker.enqueue(AgentAvailability::Account::JobEnqueuer, job_params(day_type, job_type))
    end

    def job_params(day_type, job_type)
      { time_score: time_score, job_type: job_type, day_type: day_type, shard: shard, time: time }
    end

    # Queue holiday jobs only at the start or end of the day in any timezone.
    def near_day_boundary_in_any_timezone?
      return @near_day_boundary_in_any_timezone if defined?(@near_day_boundary_in_any_timezone)
      @near_day_boundary_in_any_timezone = TimezoneDayBoundaryValidator.near_start_or_end_of_day?(time)
    end
  end
end
