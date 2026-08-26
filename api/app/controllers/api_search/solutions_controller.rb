# frozen_string_literal: true

module ApiSearch
  class SolutionsController < ApiApplicationController
    include ReadsToSlave
    include Itil::ApiSolutionsConcern
    include ApiSearch::SolutionsConstants

    before_action :load_parent, only: [:index, :show]
    before_action :load_object, only: :show

    def index
      super
      render_view(Solution::ArticleBlueprint, @items, 200, render_options)
    end

    def show
      render_view(Solution::ArticleBlueprint, @item, :ok, view: :private_api_show, root: :article)
    end

    private

    def load_parent
      @parent = current_account.tickets.find_by(display_id: params[:id])
      render_errors({id: 'Ticket does not exist for provided id'}, { code: :invalid_value }) unless @parent
    end

    def load_object
      @item = WorkspaceStrategies::Helpers::Solution.fetch(:visible_article, params[:article_id], @parent.workspace_id)
      log_and_render_404 unless @item
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS, *permitted_params)
    end

    def permitted_params
      %i(workspace_id)
    end

    def load_objects
      @items = scoper
    end

    def scoper
      params[:search_key].present? ? search_key_related_search : model_related_search
      @search_results
    end

    def construct_es_params
      super.tap do |es_params|
        es_params[:size]                = @size
        es_params[:from]                = @offset
        es_params.merge!(solution_article_es_params)
        es_params[:freshquery] = Solution::Language.freshquery unless es_params[:freshquery]
      end
    end

    def initialize_search_parameters
      super
      @klasses            = ['Solution::Article']
      @search_context     = :solutions_global_search
      @suggest            = true
      @no_render          = true
    end

    def visible_folder_ids_for_requester
      return [] unless @parent.requester

      Solution::FolderVisibilityScope.new(user: @parent.requester).call.ids
    end

    def render_options
      {
        view: :private_ticket_search_index,
        portal_host: @parent.portal_host,
        visible_folder_ids: visible_folder_ids_for_requester
      }
    end
  end
end
