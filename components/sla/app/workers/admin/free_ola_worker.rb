module Admin
  class FreeOlaWorker < Admin::OlaWorker
    sidekiq_options queue: :free_ola
  end
end