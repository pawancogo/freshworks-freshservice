# frozen_string_literal: true
module Channel
  module Device42
    class AgentsController < ApiAgentsController
      include CommonConcern
      skip_before_action :before_load_object, :load_object, :after_load_object, only: [:fetch_agents]
      skip_before_action :validate_filter_params, only: [:fetch_agents]

      def fetch_agents
        @items = fetch_by_ids
        skill_count_map = fetch_agent_with_skills if current_account.itsm_irp_agent_skills? && params['include_skill_count'] && private_api?
        view = private_api? ? :private_api : :api_v2
        options = { view: view, root: :agents, skill_count_map: skill_count_map, include_skill_count: params['include_skill_count'] }
        options[:meta] = { total_count: @total_count || @items.count } if private_api? && current_account.route_iq_enabled?
        render_blueprint(AgentBlueprint, @items, options)
      end

      private

      def fetch_by_ids
        ids = params[:ids].split(',').map(&:strip).reject(&:blank?).map(&:to_i).reject(&:zero?)
        return scoper.none if ids.blank?
        filtered_scope = scoper.where(user_id: ids).preload(:level).order('users.name', 'users.string_uc02')
        @total_count = filtered_scope.count if current_account.route_iq_enabled?
        paginate_items(filtered_scope)
      end

      def fetch_agent_with_skills
        agent_ids = @items.map(&:user_id)
        return {} if agent_ids.blank?
        service = ::SkillCore::AgentSkills::SkillCount.new(params: agent_ids)
        result = service.call
        result.success? ? result.response.transform_keys(&:to_i) : {}
      end
    end
  end
end
