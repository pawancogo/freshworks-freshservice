module Admin
  class PremiumSupervisorWorker  < Admin::SupervisorWorker
    sidekiq_options queue: :premium_supervisor
  end
end