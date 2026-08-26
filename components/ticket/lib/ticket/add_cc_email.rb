# frozen_string_literal: true
module Ticket
  class AddCcEmail
    include ParserUtil
    include Helpdesk::Permission::Ticket

    attr_reader :user_emails, :ticket, :cc_email_types

    def initialize(user_emails, ticket, cc_email_types)
      @user_emails = user_emails
      @ticket = ticket
      @cc_email_types = cc_email_types
    end

    def call
      ticket.cc_email = ticket.cc_email_hash
      valid_emails = fetch_emails
      add_cc_mails_to_ticket(valid_emails)
    end

    private

    def fetch_emails
      new_emails = user_emails - existing_cc_emails
      dropped_emails = fetch_dropped_emails(new_emails)
      (user_emails - dropped_emails.to_s.split(',')).delete_if { |x| !valid_email?(x) }
    end

    def existing_cc_emails
      fetch_valid_emails(ticket.cc_email[:reply_cc])
    end

    def fetch_dropped_emails(new_emails)
      parsed_emails = permissible_user_emails(new_emails)
      parsed_emails[:dropped_emails]
    end

    def add_cc_mails_to_ticket(valid_emails)
      cc_email_types.each do |cc_email_type|
        add_mails(valid_emails, cc_email_type)
      end
      ticket.save
    end

    def add_mails(valid_emails, cc_email_type)
      ticket.cc_email[cc_email_type] += valid_emails
      ticket.cc_email[cc_email_type] = ticket.cc_email[cc_email_type].uniq
    end
  end
end
