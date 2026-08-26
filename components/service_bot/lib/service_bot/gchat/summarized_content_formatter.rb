# frozen_string_literal: true

require 'cgi'

module ServiceBot
  module Gchat
    # Freddy sends markdown-style emphasis; Google Chat card decoratedText expects a
    # subset of HTML (see workspace/chat format-messages — card paragraph text).
    # Converts "**bold**" and single-line "*bold*" (e.g. Freddy message_text) to black bold HTML.
    class SummarizedContentFormatter
      TITLE_COLOR = '#000000'

      def self.call(text)
        return text if text.blank?

        with_double_asterisk = text.gsub(/\*\*(.+?)\*\*/m) { format_segment(Regexp.last_match(1)) }
        with_double_asterisk.gsub(/\*([^\*\n]+)\*/) { format_segment(Regexp.last_match(1)) }
      end

      def self.format_segment(inner)
        safe = CGI.escapeHTML(inner)
        "<font color='#{TITLE_COLOR}'><b>#{safe}</b></font>"
      end
      private_class_method :format_segment
    end
  end
end
