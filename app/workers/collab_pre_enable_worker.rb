class CollabPreEnableWorker < BaseWorker

  sidekiq_options queue: :collaboration_publish, retry: 5

  def perform(args)
    Collaboration::Account.new.pre_collab_enable
  end
end