# frozen_string_literal: true
class ListMetaBuilder
  attr_accessor :total_items, :total_pages, :current_page

  def initialize(items)
    @total_items = items.total_entries
    @total_pages = items.total_pages
    @current_page = items.current_page
  end
end
