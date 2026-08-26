# frozen_string_literal: true
class HybridPaginator
  PER_PAGE = 10
  def initialize(top_scope:, bottom_scope:, per_page:, page:)
    @page = [page.to_i, 1].max
    @per_page = per_page.to_i.between?(1, 30) ? per_page.to_i : PER_PAGE
    @top_scope = top_scope
    @bottom_scope = bottom_scope
  end

  def call
    top_scope_paginated + bottom_scope_paginated.to_a
  end

  def meta
    {
      current_page: @page,
      per_page: @per_page,
      total_pages: total_pages,
      count: total_records
    }
  end

  def total_records
    @_total_records ||= @top_scope.count + @bottom_scope.to_a.count
  end

  def total_pages
    @_total_pages ||= ((total_records.to_f) / @per_page).ceil
  end

  def top_scope_paginated
    @_top_scope_paginated ||= @top_scope.paginate(per_page: @per_page, page: @page)
  end

  def bottom_scope_paginated
    @_bottom_scope_paginated ||= @bottom_scope.offset(successor_offset).limit(successor_limit) if @bottom_scope
  end

  def successor_limit
    limit = @per_page - top_scope_paginated.length
    (limit < 0) ? @per_page : limit
  end

  def successor_offset
    total_count = top_scope_paginated.count
    [(@page - 1) * @per_page - total_count, 0].max
  end
end
