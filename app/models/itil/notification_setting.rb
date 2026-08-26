class Itil::NotificationSetting < ApplicationRecord
  include ParserUtil
  
  serialize :to_emails
  belongs_to_account
  belongs_to :email_notification, :class_name => "Itil::EmailNotification"
  before_save :validate_to_emails

  # Strong-params helper removed — nested attributes and controllers should handle permitted params.

  alias_attribute :notify_after, :notify_before

  def validate_to_emails
    valid_emails = fetch_valid_emails(self.to_emails)
    valid_emails = [account.primary_email_config.reply_email] if (valid_emails.blank? && self.email_notification.asset_notification?)
    self[:to_emails] = {:to_email_ids => valid_emails} 
  end

end
