class Helpdesk::Access
  module UserAccessMethods
    extend ActiveSupport::Concern

    def create_user_accesses(user_ids)
      return if user_ids.blank?
      Account.current.users.where(id: user_ids).each do |user|
        self.users << user
      end
    end
      
    def remove_user_accesses(user_ids)
      if user_ids.nil?
        Helpdesk::UserAccess.where(account_id: account_id, access_id: id).delete_all
      else
        return if user_ids.blank?
        Helpdesk::UserAccess.where(user_id: user_ids, account_id: account_id, access_id: id).delete_all
      end
    end

    def update_user_accesses(new_user_ids)
      old_user_ids = self.users.map{|user| user.id.to_s }
      to_be_removed = old_user_ids - new_user_ids
      to_be_added = new_user_ids - old_user_ids
      remove_user_accesses(to_be_removed)
      create_user_accesses(to_be_added)
    end
  end
end
