# frozen_string_literal: true
class Support::V2::UsersController < Support::V2::BaseController

  PER_PAGE = 100

  def index
    render_response(payload: users_json)
  end

  private

  def users_json
    UserBlueprint.render_as_json(
      users,
      view: :support_v2_mobile,
      meta: page_meta(users),
      root: :users,
      group_map: agent_group_map
    )
  end

  def users
    @_users ||= case
               when params[:group_id]
                 agents_in_group
               when params[:agents]
                 agents
               else
                 User.none
               end.paginate(page_params)
  end

  def agents
    current_account.users.technicians
  end

  def agents_in_group
    current_account.users.agents_by_group_id(params[:group_id])
  end

  def agent_group_map
    current_account.agent_groups.where(user_id: users.pluck(:id), observer: false)
                                .group_by(&:user_id)
                                .transform_values { |groups| groups.pluck(:group_id) }
  end
end
