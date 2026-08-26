# frozen_string_literal: true

module Support::V2::Pagination
  PER_PAGE = 10
  DEFAULT_PAGE = 1
  MAX_PAGE = 10000

  private

  def per_page
    params[:per_page].to_i.between?(1, self.class::PER_PAGE) ? params[:per_page] : self.class::PER_PAGE
  end

  def page
    page_params = params[:page].to_i
    ( page_params <= 0 || page_params > MAX_PAGE ) ? self.class::DEFAULT_PAGE : page_params
  end

  def page_meta(items)
    PaginationBlueprint.support(collection: items)
  end

  def page_params
    { page: page, per_page: per_page }
  end
end
