class BlockUser < BaseWorker
  sidekiq_options queue: :scripts
  

  def perform(args)
    user = Account.current.all_users.find_by(id: args[:user_id])
    return if user.nil? || user.email.nil? || user.blocked? || user.deleted?
    block_user(user) if SpamWatcher::Analyser.check_spam_email_domain?(user.email)
  end

  private

  def block_user(user)
    user.blocked = true
    user.blocked_at = Time.zone.now
    return unless user.save(validate: false)
    subject = "[SumoLogic Automation #{PodConfig["CURRENT_POD"]}] Blocked User #{user.id} for suspicious spamming"
    
    content = %Q(Blocked user(#{user.id}) with email(#{user.email}) from account(#{user.account_id}) with email address(#{user.email}) \
    due to the email's domain being blacklisted in Freshservice.
    To unblock the user or verify, please visit the url <a href="#{spam_url(user.id, user.account_id)}">here.</a>
    )

    CustomMailer.post(to: Helpdesk::EMAIL[:devops_email], cc: '', subject: subject, content: content).deliver_custom
  end

  def spam_url(user_id, account_id)
    "https://#{AppConfig['freshops_domain']}/spam_watch/get_spam_details/#{PodConfig['CURRENT_POD']}/#{account_id}/Tickets?user_id=#{user_id}"
  end
end