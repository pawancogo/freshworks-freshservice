# frozen_string_literal: true
require 'redcarpet'
require 'redcarpet/render_strip'
require 'reverse_markdown'
module MarkdownUtils
  # escape_html: escape any HTML tags.
  # hard_wrap: insert HTML <br> tags inside paragraphs where the original Markdown document had newlines (by default, Markdown ignores these newlines).
  # :no_intra_emphasis: do not parse emphasis inside of words. Strings such as foo_bar_baz will not generate <em> tags.
  # :tables: parse tables, PHP-Markdown style.
  # :strikethrough: parse strikethrough, PHP-Markdown style. Two ~ characters mark the start of a strikethrough, e.g. this is ~~good~~ bad.
  # More options available at: https://github.com/vmg/redcarpet
  HTML_RENDERER = CollaborationMarkdownUtils.new(escape_html: true, hard_wrap: true)
  REDCARPET_HTML = Redcarpet::Markdown.new(HTML_RENDERER, tables: true, no_intra_emphasis: true, strikethrough: true)
  REDCARPET_TEXT = Redcarpet::Markdown.new(Redcarpet::Render::StripDown)

  private_constant :REDCARPET_HTML, :REDCARPET_TEXT
  def self.markdown_to_html(markdown_text)
    REDCARPET_HTML.render(markdown_text)
  end

  def self.markdown_to_text(markdown_text)
    REDCARPET_TEXT.render(markdown_text)
  end

  def self.html_to_markdown(html_text, convert_to_slack_format)
    markdown_value = ReverseMarkdown.convert(html_text, unknown_tags: :bypass, github_flavored: false)
    if convert_to_slack_format
      markdown_value = markdown_value.gsub(/\*\*(.*?)\*\*/, '*\1*') # Convert **bold** to *bold*
      markdown_value = markdown_value.gsub(/\[([^\]]+)\]\(([^)]+)\)/, '<\2|\1>') # Convert [display text](url) to <url|display text>
    end
    markdown_value
  end
end
