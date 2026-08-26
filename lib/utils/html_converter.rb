# frozen_string_literal: true

module Utils
  module HtmlConverter
    def html_to_plain_text(html_content)
      sanitized_html = Helpdesk::HtmlSanitizer.clean(html_content)
      plain_text = Helpdesk::HtmlSanitizer.plain(sanitized_html).strip.gsub("&nbsp;", " ")
      plain_text
    end
  end
end
