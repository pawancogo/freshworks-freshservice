module Helpdesk::Permission
  module Ticket

    include Helpdesk::Permission::Util

    def can_create_ticket? email
      valid_permissible_user? email
    end

    def permissible_user_emails emails
      valid_emails(Account.current, emails)
    end

    def fetch_permissible_cc(user, cc_emails, account = Account.current)
      return cc_emails, [] if (!account.restricted_helpdesk? || (user.present? && user.agent?))
      emails = permissible_user_emails(cc_emails)
      return emails[:valid_emails], emails[:dropped_emails].split(",")
    end

  end
end