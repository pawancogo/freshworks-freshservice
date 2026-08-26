module Admin
  class FreeSlaWorker < Admin::SlaWorker
    sidekiq_options queue: :free_sla
  end
end