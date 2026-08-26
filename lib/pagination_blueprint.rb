# frozen_string_literal: true

class PaginationBlueprint
  def self.support(collection:)
    {
     current_page: collection.current_page,
     per_page: collection.per_page,
     total_pages: collection.total_pages,
     total_entries: collection.total_entries
    }
  end

  def self.api_search(collection:)
    {
      current: collection.current_page,
      prev: collection.previous_page,
      last: collection.total_pages,
      total_count: collection.total_entries,
      next: collection.next_page
    }
  end

  def self.support_search(collection: , per_page:)
    {
      current_page: collection.current_page,
      per_page: per_page,
      total_entries: collection.total_entries,
      total_pages: (collection.total_entries.to_f / per_page).ceil
    }
  end
end
