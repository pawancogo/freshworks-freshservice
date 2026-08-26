class Workers::DetectUsersLanguage < BaseWorker
  sidekiq_options queue: :detect_user_language

  def perform(args)
    user = Account.current.all_users.find(args[:user_id])
    Helpdesk::DetectUserLanguage.set_user_language!(user, args[:text], Thread.current[:message_uuid]) if user
  end
end
