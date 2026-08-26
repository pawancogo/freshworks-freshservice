# frozen_string_literal: true
module SkillCore
  class SkillsController < SkillCore::ApplicationController
    around_replica_for(actions: %i(index))
    before_action :sanitize_search_params, only: [:index]

    def index
      skills = scoper.search(params[:search])
      @pagy, @items = pagy_countless(skills, items: per_page, page: page)
      render_response(records: @items)
    end

    private

    def scoper
      Account.current.skills
    end

    def admin_module
      true
    end

    def sanitize_search_params
      return if params[:search].blank?
      params[:search] = params[:search].downcase.strip
    end

    def blue_print
      SkillCore::SkillBlueprint
    end

    def render_response(records: @item, status: :ok)
      render_view(blue_print, records, status, blueprinter_options)
    end

    def validate_filter_params
      params.permit(Constants::FILTERABLE_FIELDS)

      @filter = Skills::SkillFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def blueprinter_options
      return unless index?

      options = { view: :show, root: :skills }
      options[:meta] = { 'has_next' => @pagy.next.present? }
      options
    end
  end
end
