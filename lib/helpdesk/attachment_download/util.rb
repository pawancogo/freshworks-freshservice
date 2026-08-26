# frozen_string_literal: true
module Helpdesk::AttachmentDownload::Util
  CONTENT_DISPOSITION_OPTION = {
    response_content_disposition: 'attachment'
  }.freeze

  CHROME_BROWSER = 'Chrome'.freeze

  def force_download?(attachment)
    begin
      user_agent = request.env['HTTP_USER_AGENT'] if request.present?

      # This is to force download pdf attachments in chrome browser due to pdf vulnerability in chrome.
      attachment.pdf? && user_agent.present? && user_agent.include?(CHROME_BROWSER)
    rescue
      false
    end
  end
end
