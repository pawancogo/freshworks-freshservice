class EmailNotificationAgent < ApplicationRecord
  
  self.primary_key = :id
  
  belongs_to :email_notification
  belongs_to :user
  belongs_to_account
  
  validates_uniqueness_of :user_id, :scope => :email_notification_id
  after_destroy_commit :clear_notify_cache

  def clear_notify_cache
    email_notification.clear_notify_cache(nil)
  end
  
end
