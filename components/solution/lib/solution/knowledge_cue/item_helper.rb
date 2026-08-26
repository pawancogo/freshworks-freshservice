# frozen_string_literal: true
require 'pagy'
require 'pagy/extras/countless'
module Solution::KnowledgeCue::ItemHelper
  include Solution::KnowledgeCue::Constants
  include Pagy::Backend

  def meta_information(items)
    meta = { page_number: current_page, page_size: ITEMS_PER_PAGE }
    meta.merge!(total_items: items.size) if show_count?
    meta
  end

  private

  def paginate_items(items)
    _pagy, items = items.is_a?(Array) ? pagy_array(items, page: current_page, items: ITEMS_PER_PAGE) : pagy_countless(items, page: current_page, items: ITEMS_PER_PAGE)
    items
  end

  def current_page
    (options[:page] || DEFAULT_PAGE).to_i
  end

  def show_count?
    options[:include]&.include?('count') || current_page == 1
  end
end
