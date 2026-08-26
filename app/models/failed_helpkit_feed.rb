class FailedHelpkitFeed < ActiveRecord::Base
  not_sharded
  self.primary_key = :id
  # def reenqueue
  #   # Re-enqueue into sidekiq after setting current_account
  # end
end