# frozen_string_literal: true

module AgentAvailability
  class TimeScoreUpdaterOnDstWorker < BaseWorker
    sidekiq_options queue: :schedule_in_kairos, retry: 3

    def perform(args)
      timezones = extract_timezones(args)
      return if timezones.blank?

      log_trigger(timezones)

      AgentAvailability::TimeScoreUpdaterOnDst.call(timezones)
    end

    private

    def extract_timezones(args)
      args.with_indifferent_access.fetch(:timezones, nil)
    end

    def log_trigger(timezones)
      TaggedLogWriter.info(
        msg: "DST timescore update triggered for timezones=#{timezones}",
        tag: self.class.name
      )
    end
  end
end