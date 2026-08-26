# frozen_string_literal: true

module Channel
  module Internal
    class RequesterGroupsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: %i[fetch_requesters index]
      skip_before_action :validate_filter_params, only: [:index]
      before_action :validate_member_filter_params, only: [:members]
      before_action :validate_pagination_params, only: [:index]

      def index
        @items = scoper.joins(:workspace).merge(Workspace.active_workspaces).order(:name)
        @items = paginate_items(@items)
        render_view(Itil::RequesterGroupBlueprint, @items, :ok, { view: :public_api, root: :requester_groups })
      end

      def show
        render_options = { view: :public_api, root: :requester_group, include: params[:include]&.split(',') }
        @response_data = Itil::RequesterGroupBlueprint.render_as_hash(@item, render_options)
        render '/response'
      end

      def fetch_requesters
        render_options = { view: :public_api, root: :requester_groups, include: params[:include]&.split(',') }
        @response_data = Itil::RequesterGroupBlueprint.render_as_hash(fetch_by_ids, render_options)
        render '/response'
      end

      def members
        page_num = (@member_filter.page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
        per_page_num = (@member_filter.per_page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
        requesters = @item.requesters.visible.paginate(page: page_num, per_page: per_page_num)
        meta = { count: requesters.total_entries, page: page_num, per_page: per_page_num }
        render_view(UserBlueprint, requesters, 200, { view: :channel_api_group_member, root: :users, meta: meta })
      end

      private

      def scoper
        current_account.requester_groups
      end

      def load_object
        @item = scoper.find(params[:id].to_i) rescue nil
        log_and_render_404 unless @item
      end

      def fetch_by_ids
        ids = params[:ids].split(',')
        ids.present? ? current_account.requester_groups.where(id: ids) : []
      end

      def validate_pagination_params
        params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS)
        @pagination_filter = FilterValidation.new(params, nil, true)
        render_errors(@pagination_filter.errors, @pagination_filter.error_options) unless @pagination_filter.valid?
      end
    end
  end
end
