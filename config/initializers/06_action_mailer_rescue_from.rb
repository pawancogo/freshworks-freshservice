# frozen_string_literal: true

# using ActiveJob as a intermediary to use rescue_from
# ActionMailer supports rescue_from by default from rails 5+
# we can remove the active_job dependency from next upgrade


# ActionMailer::DeliveryJob to be used when we start using active job for emails
# ActionMailer::DeliveryJob.rescue_from(Net::SMTPFatalError, with: :custom_retry)

# ActionMailer::DeliveryJob.rescue_from(Net::SMTPSyntaxError, with: :custom_retry)
Rails.application.reloader.to_prepare do
module ActionMailer
  # class DeliveryJob < ActiveJob::Base

  #   MESSAGE_ERRORS = ["max message size exceeded", "500 5.5.1 Command"]
  #   # LINE_LENGTH_ERROR = "line length exceeded"

  #   def custom_retry(error)
  #     return if Thread.current[:active_job_custom_retry]
  #     Thread.current[:active_job_custom_retry] = true
  #     begin
  #       if MESSAGE_ERRORS.any? {|error_message| error.message.include?(error_message) }
  #         Thread.current[:message_length_exceeded] = error.message
  #       # elsif error.message.downcase.include?(LINE_LENGTH_ERROR)
  #         # Thread.current[:line_length_exceeded] = true
  #       else
  #         raise error
  #       end
  #       perform(*arguments)
  #     ensure
  #       # Thread.current[:line_length_exceeded] = nil
  #       Thread.current[:message_length_exceeded] = nil
  #       Thread.current[:active_job_custom_retry] = nil
  #     end
  #   end
  # end

  class MessageDelivery < Delegator

    include Helpdesk::PrivateInlineAttachments
    MESSAGE_ERRORS = ["max message size exceeded", "500 5.5.1 Command", "552 Quota exceeded"]
    EMAIL_FUP_RATE_LIMIT_ERROR = '451 4.3.0 Rate Limit Exceeded'
    SYNTAX_ERRORS = ["553 5.1.3 Syntax error in recipient address", "501 5.1.3 Invalid address", "501 5.1.3 Bad recipient address syntax", "501 5.1.7 Syntax error in sender address"]

    def deliver_custom
      begin
        deliver_now
      rescue Net::SMTPFatalError, Net::SMTPSyntaxError => e
        if MESSAGE_ERRORS.any? { |error_message| e.message.include?(error_message) } && message.has_attachments?
          # Below handling done for accounts with private inline feature.
          # If Message size exceeds due to the attached inline image => we will drop the original image and add the compressed image in content id and add original url in anchor tag
          # If Message size exceeds due to only helpdesk attachments we will drop and resend
          # We use COMPRESSED-IMAGE just to avoid looping issue. So that we can know we just retrying once with compressed image
          if Account.current.features_included?(:private_inline) && !(message.header.fields.include?('COMPRESSED-IMAGE'))
            message_html_text = message.html_part.body.to_s
            if message_html_text.include?("<img")
              message.parts.delete_if { |p| (!p.attachment? || (p.attachment? && p.inline?)) } if message.has_attachments? # This will delete all the existing body and inline attachment content id. But will keep the helpdesk attachments
              updated_new_body = process_compressed_image(message_html_text)
              message.html_part=(updated_new_body)
              message.header['COMPRESSED-IMAGE'] = 'true'
              Rails.logger.info "Mail size too large for private inline. Trying compressed image => #{Account.current.id}"
            else
              Rails.logger.info "Mail size too large for private inline. Dropping attachments since no image tags => #{Account.current.id}"
              message.without_attachments!
            end
          else
            Rails.logger.info "Mail size too large. Dropping attachments => #{Account.current.id}"
            message.without_attachments!
          end
          deliver_now
        elsif SYNTAX_ERRORS.any? { |error_message| e.message.include?(error_message) }
          Rails.logger.debug "Invalid Recipient Address Error: #{e.message}"
        else
          Rails.logger.info "Exception while submitting email: #{e.message}, message_id: #{message.message_id}"
          raise e
        end
      rescue Net::SMTPServerBusy => e
        Rails.logger.info "Email rejected as default mailbox hourly rate limit reached for account_id: #{Account.current&.id}, message_id: #{message.message_id}" if e.message.include?(EMAIL_FUP_RATE_LIMIT_ERROR)
      rescue Timeout::Error => e
        Rails.logger.info "Timeout while submitting email: #{e.message}, message_id: #{message.message_id}"
        raise e
      end
    end
  end
end
end
