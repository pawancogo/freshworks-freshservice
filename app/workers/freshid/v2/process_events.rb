class Freshid::V2::ProcessEvents < BaseWorker
  sidekiq_options queue: :freshid_events, retry: 0, backtrace: true, failures: :exhausted

  def perform(args)
    Freshid::V2::EventProcessor.new(args).process
  end
end