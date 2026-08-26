module Scheduler
  class KairosScheduler < BaseWorker
    sidekiq_options queue: :schedule_in_kairos, retry: 3

    def perform(args)
      if args[:method].eql?("enque_job".freeze)
        KairosWrapper.enque_job(args.deep_symbolize_keys)
      elsif args[:method].eql?("deque_job".freeze)
        KairosWrapper.deque_job(args.deep_symbolize_keys)
      end
    end

  end
end