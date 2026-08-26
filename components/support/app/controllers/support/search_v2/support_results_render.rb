# frozen_string_literal: true

module Support::SearchV2::SupportResultsRender
  include Support::V2::ResponseRenderer

  private

  BLUEPRINT_MAP = { solutions: Solution::ArticleBlueprint,
                    tickets: ::Ticket::TicketBlueprint,
                    archived_tickets: ::Ticket::TicketBlueprint,
                    journey_requests: Journeys::JourneyRequestBlueprint,
                    catalog_items: Catalog::ItemBlueprint,
                    changes: Change::ChangeBlueprint }.with_indifferent_access

  def choose_layout
    current_account.support_v2? ? 'support_v2' : super
  end

  def process_all_results_for_support_v2
    @search_results = {}
    searchable_types_v2.zip(@items).each do |document, results|
      @search_results[document] = BLUEPRINT_MAP[document].render_as_json(results || [], view: :support_search, translate: apply_catalog_item_translations?)
    end
  end

  def process_results_for_support_v2
    @search_results = BLUEPRINT_MAP[action].render_as_json(@result_set, view: :support_search, root: action,
                                                           meta: search_page_meta, translate: apply_catalog_item_translations?)
    render_results_for_support_v2
  end

  def render_results_for_support_v2
    render_response(payload: @search_results)
  end

  def search_page_meta
    PaginationBlueprint.support_search(collection: @result_set, per_page: @size)
  end

  def searchable_types_v2
    index_of_sc = searchable_types.index('service_catalog')
    searchable_types[index_of_sc] = 'catalog_items' if index_of_sc
    searchable_types
  end

  def apply_catalog_item_translations?
    current_account.aurora_search_enabled? && params[:aurora_search].present?
  end
end
