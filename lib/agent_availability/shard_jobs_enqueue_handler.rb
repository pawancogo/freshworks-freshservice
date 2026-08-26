# frozen_string_literal: true
module AgentAvailability
  class ShardJobsEnqueueHandler
    attr_reader :curr_time, :time_score

    def initialize(curr_time: Time.now.utc)
      @curr_time = curr_time
      @time_score = normalized_time_score
      @failed_shards = []
    end

    def call
      process_all_shards
      handle_failures if @failed_shards.any?
    end

    private

    def process_all_shards
      Sharding.all_shards.each do |shard|
        ShardJobProcessor.new(shard: shard, time_score: time_score, time: curr_time).call
      rescue => e
        log_shard_error(shard, e)
        @failed_shards << shard
      end
    end

    def normalized_time_score
      UtcTimeScoreCalculator.weekly_score(curr_time.strftime("%A %I:%M %p UTC%:z"))
    end

    def handle_failures
      raise StandardError, "Failed to enqueue jobs for shards: #{@failed_shards.join(', ')}"
    end

    def log_shard_error(shard, error)
      AgentAvailability::Logger.error(
        tag: 'AVAILABILITY-UPDATE-JOBS-FAILURE',
        message: "Error while processing shard: #{shard}",
        exception: error
      )
    end
  end
end
