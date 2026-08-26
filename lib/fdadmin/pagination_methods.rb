# frozen_string_literal: true
module Fdadmin::PaginationMethods
  protected

  def paginated_response
    filtered_count = nil
    full_list_count = @full_list.count
    unless params[:search_flag].blank?
      @full_list = @full_list.select { |s| search(s) }
      filtered_count = @full_list.count
    end
    paginated_list = @full_list.paginate(page: params[:page], per_page: params[:per_page])
    {
      list: paginated_list,
      total_count: full_list_count,
      total_filtered: filtered_count.nil? ? full_list_count : filtered_count
    }
  end

  def search(search_var)
    regex = Regexp.new(params[:search_flag], Regexp::IGNORECASE)
    search_var.is_a?(Array) ? search_var.any? { |s| s =~ regex } : search_var =~ regex
  end
end
