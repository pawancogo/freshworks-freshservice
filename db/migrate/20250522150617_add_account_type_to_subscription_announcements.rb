class AddAccountTypeToSubscriptionAnnouncements < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    itsm_account_type = ['itsm']
    SubscriptionAnnouncement.find_each do |announcement|
      next if announcement.criteria.blank?

      criteria = announcement.criteria
      criteria['account_type'] = itsm_account_type
      # don't think we're caching announcements, so this should be safe
      announcement.update_column(:criteria, criteria)
    end
  end
end
