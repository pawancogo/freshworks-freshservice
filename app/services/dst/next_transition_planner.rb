# frozen_string_literal: true

module Dst
  class NextTransitionPlanner
    DEFAULT_LOOKAHEAD = 6.months

    Cohort = Struct.new(
      :transition_time, # TZInfo::Timestamp (UTC)
      :timezones,       # ["America/Chicago", ...]
      keyword_init: true
    )

    attr_reader :to_invoke, :lookahead

    def initialize(to_invoke:, lookahead: DEFAULT_LOOKAHEAD)
      @to_invoke = to_invoke
      @lookahead = lookahead
    end


    def schedule_all_from_used_timezones
      schedule_next_for_timezones(all_timezones)
    end

    def schedule_next_for_timezones(timezones)
      cohorts = build_cohorts_for(timezones)

      cohorts.each_value do |cohort|
        schedule_kairos_job_for(cohort)
      end

      log_info("Scheduled DST transition kairos job for #{cohorts.size} DST cohorts")
    rescue => e
      log_error("Scheduling failed: #{e.message}")
      raise
    end

    private

    # Cohort Derivation
    # --------------------------------------------------

    def build_cohorts_for(timezones)
      now = Time.current.utc
      timezones = Array(timezones).compact

      timezones.each_with_object({}) do |timezone, cohorts|
        zone = ActiveSupport::TimeZone[timezone]

        transition = next_dst_transition(zone.tzinfo, now)
        next unless transition

        add_to_cohort(cohorts, timezone, transition)
      end
    end

    def add_to_cohort(cohorts, timezone, transition)
      key = cohort_key(transition.at.value)

      cohorts[key] ||= Cohort.new(
        transition_time: transition.at,
        timezones: []
      )

      cohorts[key].timezones << timezone
    end

    def next_dst_transition(tzinfo, now)
      tzinfo
        .transitions_up_to(now + lookahead, now)
        .find { |t| dst_boundary?(t) }
    end

    def dst_boundary?(transition)
      previous = transition.previous_offset
      current  = transition.offset
      return false unless previous
      current.dst? != previous.dst?
    end

    def schedule_kairos_job_for(cohort)
      GlobalSidekiqWorker.enqueue(
        Scheduler::KairosScheduler,
        kairos_args_for(cohort)
      )
    end

    def kairos_args_for(cohort)
      timezones_str = cohort.timezones.join(',')
      {
        global: true,
        method: 'enque_job',
        id: cohort_key(cohort.transition_time.value),
        scheduled_time: cohort.transition_time.to_time.utc.iso8601,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: {
          to_invoke: to_invoke
        },
        job_data: { timezones: timezones_str }
      }
    end

    def cohort_key(epoch)
      "dst:#{epoch}"
    end

    def all_timezones
      @all_timezones ||= ActiveSupport::TimeZone.all.map(&:name)
    end

    def log_info(message)
      TaggedLogWriter.info(
        msg: message,
        tag: self.class.name
      )
    end

    def log_error(message)
      TaggedLogWriter.error(
        msg: message,
        tag: self.class.name
      )
    end
  end
end