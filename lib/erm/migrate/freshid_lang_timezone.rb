# frozen_string_literal: true
module Erm::Migrate
  class FreshidLangTimezone
    def self.execute!(args = {})
      curr_account = Account.current
      return true unless curr_account.freshid_org_v2_enabled?
      curr_account.all_users.where(deleted: 0).find_each(batch_size: 500) do |user|
        freshid_params = {}
        freshid_params[:timezone] = user.time_zone
        freshid_params[:locale] = User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s.presence.nil? ? User::FRESHID_LANGUAGE_MAPPING_INVERT['en'].to_s : User::FRESHID_LANGUAGE_MAPPING_INVERT[user.language].to_s
        freshid_uuid = user.freshid_user_id || user&.freshid_authorization&.uid
        Freshid::V2::Models::User.new({ id: freshid_uuid }).update(freshid_params) if freshid_uuid.present?
      end
      true
    end
  end
end
