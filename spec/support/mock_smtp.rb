# frozen_string_literal: true

# Mock SMTP class for testing email delivery in integration tests
# Captures delivered emails for verification without sending real emails
#
# Usage:
#   mock_smtp = MockSmtp.new
#   mock_smtp.deliver!(mail)
#   expect(mock_smtp.delivered_mails).to include(mail)
#
class MockSmtp
  attr_reader :delivered_mails

  def initialize
    @delivered_mails = []
  end

  def deliver!(mail)
    @delivered_mails << mail
  end

  def clear_mails
    @delivered_mails = []
  end
end
