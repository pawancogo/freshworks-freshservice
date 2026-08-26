# frozen_string_literal: true

module EmailParserUtil
  include AccountConstants

  def parse_email(email)
    if email =~ /(.+) <(.+?)>/
      name = $1
      email = $2
    elsif email =~ /<(.+?)>/
      email = $1
    else email =~ EMAIL_REGEX
         email = $1
    end
    { email: email, name: name }
  end

  def compare_emails(email1, email2)
    !!(email1&.casecmp?(email2))
  end
end
