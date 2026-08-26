# frozen_string_literal: true
module TimeOff
  module Services
    class ScheduleTimeOffInKairos < ::ApplicationService
      attr_reader :time_off, :only_end

      def initialize(time_off:, only_end: false)
        @time_off = time_off
        @only_end = only_end
      end

      def call
        schedule_jobs
      end

      private

      def schedule_jobs
        %w[start end].each do |type|
          next if only_end && type == "start"
          SidekiqWorker.enqueue(Scheduler::KairosScheduler, { method: "enque_job", id: time_off.id, scheduled_time: time_off.send("#{type}_date").iso8601, partition: KairosWrapper::HIGH_RPM, webhook_params: { account_id: time_off.account_id, version: time_off.send("#{type}_date").to_i, to_invoke: "#{type}_time_off_availability_update" } })
        end
      end
    end
  end
end
