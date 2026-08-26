# frozen_string_literal: true
require 'redcarpet'
class CollaborationMarkdownUtils < Redcarpet::Render::HTML
  LIST_MAPPING = { unordered: 'ul', ordered: 'ol' }
  private_constant :LIST_MAPPING

  def list(contents, list_type)
    padding_style = 'padding-left: 15px;'
    "<#{LIST_MAPPING[list_type]} style=\"#{padding_style}\">#{contents}</#{LIST_MAPPING[list_type]}>"
  end
end
