# frozen_string_literal: true

module PaginationCommonMethods
  PAGE_LIMIT = 30

  def per_page
    return PAGE_LIMIT if params[:per_page].blank? || params[:per_page].to_i > 100
    params[:per_page].to_i
  end

  def page
    return 1 if params[:page].blank?
    params[:page].to_i
  end

  def previous_and_next(list, current_item)
    index = list.index(current_item)
    return { previous_id: nil, next_id: nil } unless index
    {
      previous_id: index.positive? ? list[index - 1] : nil,
      next_id: (index < list.length - 1) ? list[index + 1] : nil
    }
  end
end
