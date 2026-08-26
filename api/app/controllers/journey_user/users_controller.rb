# frozen_string_literal: true

module JourneyUser
  class UsersController < ApiApplicationController
    MAX_LIMIT = 30
    skip_before_action :load_object
    skip_before_action :check_privilege, only: [:index]
    before_action :require_feature
    before_action :validate_filter_params, only: [:index]

    # GET /api/_/journey/users
    # Query params:
    # - ids[]=1&ids[]=2 or ids=1,2
    # - page_no=1
    # - limit=30
    def index
      page = [params.fetch(:page_no, 1).to_i, 1].max
      limit = params.fetch(:limit, 30).to_i
      limit = [[limit, 1].max, MAX_LIMIT].min
      items = filtered_scope.paginate(page: page, per_page: limit)
      users_payload = UserBlueprint.render_as_hash(items, view: :user_list)
      meta = {
        page_no: items.try(:current_page) || page,
        limit: limit,
        total_items: items.try(:total_entries) || items.count,
        total_pages: items.try(:total_pages) || 1,
        current_page: items.try(:current_page) || page
      }
      @json_response = { users: users_payload, meta: meta }.to_json
      render '/json_response'
    end

    private

    def scoper
      Account.current.all_users_including_guest
    end

    # no blueprint_options needed; using render_as_hash and /json_response

    def validate_filter_params
      filters = [
        extract_ids(params[:ids]).present?,
        extract_ids(params[:agent_group_ids]).present?,
        extract_ids(params[:requester_group_ids]).present?
      ]

      return if filters.one?

      render_error_and_return(:invalid_filter_params, :bad_request)
    end

    def require_feature
      render_request_error(:require_feature, 403) unless Account.current.features_included?(:journeys)
    end

    def extract_ids(param)
      return [] if param.blank?

      # The Ruby shortcut: handles strings, arrays, and nils in one flow
      Array(param).flat_map { |id| id.to_s.split(',') }.map(&:strip).compact_blank
    end

    def filtered_scope
      ids = extract_ids(params[:ids])
      agent_groups = extract_ids(params[:agent_group_ids])
      requester_groups = extract_ids(params[:requester_group_ids])

      scope = scoper.where(id: ids) if ids.any?

      if agent_groups.any?
        scope = scoper.joins(:agent_groups)
                      .where(agent_groups: { group_id: agent_groups, observer: false })
                      .distinct
      end

      if requester_groups.any?
        scope = scoper.joins(:requester_group_mappings)
                      .where(itil_requester_group_mappings: { group_id: requester_groups })
                      .distinct
      end

      scope
    end
  end
end
