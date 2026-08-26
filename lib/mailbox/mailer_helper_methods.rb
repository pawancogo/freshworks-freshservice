module Mailbox::MailerHelperMethods

  def configure_mailbox(user, portal)
  	unless portal.blank? || portal.primary_email_config.blank?
      self.class.set_email_config portal.primary_email_config
    else
      self.class.set_email_config user.account.primary_email_config
    end
  end
end
