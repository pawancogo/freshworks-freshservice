# frozen_string_literal: true
module Seeds
  module Account
    class SystemUser < Seeds::BaseFixture
      def seed
        User.seed(:account_id, :email) do |u|
          u.account_id = current_account.id
          u.name = User::USER_TYPE_NAME[:system_user]
          u.email = "system-noreply@#{current_account.full_domain}"
          u.skip_freshid = true if current_account.aloha_signup?
          u.user_role = User::USER_TYPE_CODE[:system_user]
        end
      end
    end
  end
end
