# frozen_string_literal: true

module ServiceBot
  module A3
    # Converts A3 HTML snippets (e.g. <p>, <br>, <strong>) to plain text for Slack mrkdwn
    # and MS Teams, which do not render HTML tags in bot messages.
    module HtmlToPlainText
      def self.sanitize(html)
        return '' if html.blank?

        normalized = html.to_s
          .gsub(/\r\n/, "\n")
          .gsub(%r{<br\s*/?>}i, "\n")
          .gsub(%r{</p>}i, "\n")
          .gsub(%r{</div>}i, "\n")
          .gsub(/<p[^>]*>/i, '')
          .gsub(/<div[^>]*>/i, "\n")

        plain = Helpdesk::HtmlSanitizer.plain(normalized)
        plain.to_s.strip
      end
    end
  end
end
