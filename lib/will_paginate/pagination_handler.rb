# frozen_string_literal: true

module WillPaginate
  class PaginationHandler < ApplicationService
    def initialize(total_entries:, paginated_results:, current_page: nil)
      @total_entries = total_entries
      @current_page = current_page
      @paginated_results = paginated_results
    end

    def call
      @paginated_results.total_entries = @total_entries
      @paginated_results.instance_variable_set(:@current_page, ::WillPaginate::PageNumber((@current_page || 1).to_i))
    end
  end
end
