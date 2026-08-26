# frozen_string_literal: true
module Ticket::RequestItemsConstants
  PERMITTED_INDEX_PARAMS = %i(filter category_id search_term workspace_id aurora_search)
  POPULAR_ITEMS_SIZE = 3
  ALLOWED_FILTERS = %w(frequently_requested permanent_non_bundle non_create_child non_bundle)

  PERMITTED_CATEGORIES_PARAMS = %i(filter workspace_id include category_hierarchy)
  ALLOWED_CATEGORY_FILTERS = %w(permanent_non_bundle non_create_child non_bundle)

  ALLOWED_SHOW_FIELDS = %w(view requested_item_id lang)

  PREVIEW = 'preview'
  APPLICABLE_TO_WORKSPACE_ID = %i(applicable_to_workspace_id)

  PERMITTED_ADDITIONAL_ITEMS_PARAMS = %i(view search_term lang)

  ALLOWED_ADDITIONAL_ITEMS_VIEWS = %w(preview)

  LOAD_OBJECT_EXCEPT = %i(categories)
end
