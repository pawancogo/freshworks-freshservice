module Admin
  class FreeSupervisorWorker < Admin::SupervisorWorker
    sidekiq_options queue: :free_supervisor
  end
end