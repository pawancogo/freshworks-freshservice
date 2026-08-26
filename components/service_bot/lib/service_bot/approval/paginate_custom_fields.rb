# frozen_string_literal: true
require 'pagy'
class ServiceBot::Approval::PaginateCustomFields
  include Pagy::Backend

  def initialize(items:, page_number: 1, per_page: 100)
    @items = items
    @page_number = page_number
    @per_page = per_page
  end

  def call
    paginate_items
  end

  private

  def paginate_items
    pagy_array(@items, items: @per_page, page: @page_number)
  end
end
