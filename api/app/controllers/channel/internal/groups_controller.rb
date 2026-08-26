# frozen_string_literal: true

module Channel
  module Internal
    class GroupsController < ::ApiGroupsController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: %i[fetch_groups all_groups]
      before_action :validate_member_filter_params, only: [:members]
      before_action :validate_pagination_params, only: [:all_groups]

      def show
        @response_data = GroupBlueprint.render_as_hash(@item, { view: :private_api, root: :group, include: @include_validation.include_array })
        render '/response'
      end

      def fetch_groups
        @items = fetch_by_ids
        render_blueprint(@items, :groups)
      end

      def all_groups
        @items = current_account.groups.includes(:agent_groups, :approval_module_mappings).order(:name)
        @items = paginate_items(@items)
        render_blueprint(@items, :groups)
      end

      def members
        page_num = (@member_filter.page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
        per_page_num = (@member_filter.per_page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
        agents = @item.agents.paginate(page: page_num, per_page: per_page_num)
        meta = { count: agents.total_entries, page: page_num, per_page: per_page_num }
        render_view(UserBlueprint, agents, :ok, { view: :channel_api_group_member, root: :users, meta: meta })
      end

      private

      def group_params
        super.tap do |arr|
          arr.push(:ocs_schedule_id) if current_account.oncall_scheduling_enabled?
        end
      end

      def permit_cname
        :group
      end

      def validate_url_params
        params.permit(*ApiConstants::DEFAULT_PARAMS, *GroupConstants::SHOW_FIELDS)
        allowed_include = ::GroupConstants::ALLOWED_INCLUDE_PARAMS
        @include_validation = ApiIncludeValidation.new(params, allowed_include)
        render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
      end

      def fetch_by_ids
        ids_param = params[:ids]
        if ids_param.is_a?(Array)
          ids = ids_param.map(&:to_i).reject(&:zero?)
        else
          ids = ids_param.to_s.split(',').map(&:strip).reject(&:blank?).map(&:to_i).reject(&:zero?)
        end
        return current_account.groups.none if ids.blank?
        filtered_groups = current_account.groups.includes(:agent_groups, :approval_module_mappings).where(id: ids).order(:name)
        paginate_items(filtered_groups)
      end

      def validate_pagination_params
        params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS)
        @pagination_filter = FilterValidation.new(params, nil, true)
        render_errors(@pagination_filter.errors, @pagination_filter.error_options) unless @pagination_filter.valid?
      end
    end
  end
end
