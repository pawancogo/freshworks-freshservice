# frozen_string_literal: true

module Catalog::ServiceItems
  class ApiSearch
    def initialize(params:, user:)
      @current_account = Account.current
      @search_term = params[:search_term]
      @page = params[:page].to_i
      @per_page = params[:per_page].to_i
      user.make_current
    end

    def call
      return default_response if @search_term.blank?
      items = searched_items
      Catalog::ItemBlueprint.render_as_hash(items, view: :public_api, root: :service_items, meta: ListMetaBuilder.new(items))
    end

    private

    def default_response
      {
        service_items: [],
        meta: {}
      }
    end

    def searched_items
      Catalog::Item.search_item(@current_account, nil, @search_term, args, page, per_page)
    end

    def args
      args_hsh = {
        only_published: true,
        visibility_filter: true,
        load: [:icon],
        workspace_id: Workspace.current.display_id
      }
      args_hsh
    end

    def page
      (@page < 1) ? 1 : @page
    end

    def per_page
      @per_page.between?(1, ApiSearchConstants::MAX_ITEMS_PER_PAGE) ? @per_page : ApiSearchConstants::MAX_ITEMS_PER_PAGE
    end
  end
end
