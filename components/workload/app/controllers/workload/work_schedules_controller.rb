# frozen_string_literal: true

class Workload::WorkSchedulesController < Workload::ApplicationController
  MEMBER_TYPES = {
    agents: :technicians,
    pm_requesters: :pm_requesters
  }

  before_action :log_and_store_cname_params, only: [:create, :update]

  def index
    @response_data = { work_schedules: WorkScheduleBlueprint.render_as_hash(load_objects, { view: :private_api_index }) }
    render '/response'
  end

  def show
    @response_data = { work_schedule: WorkScheduleBlueprint.render_as_hash(@item, { view: :private_api_index, include_association: [:business_calendar] }) }
    render '/response'
  end

  def create
    if @item.save
      @response_data = { work_schedule: WorkScheduleBlueprint.render_as_hash(@item, { view: :private_api_index, include_association: [:business_calendar] }) }
      render '/response'
    else
      render_custom_errors
    end
  end

  def update
    if @item.update(params[cname])
      @response_data = { work_schedule: WorkScheduleBlueprint.render_as_hash(@item, { view: :private_api_index, include_association: [:business_calendar] }) }
      render '/response'
    else
      render_custom_errors
    end
  end

  def members
    members_type = MEMBER_TYPES[params[:type].to_sym] if params[:type].present?
    members = @item.users
    members = members.send(members_type) if members_type.present?
    members = members.paginate(page: page, per_page: per_page)
    @response_data = {
      members: UserBlueprint.render_as_hash(members, { view: :summary }),
      meta: {
        total_pages: members.total_pages,
        total: members.total_entries,
        page: members.current_page
      }
    }
    render '/response'
  end

  private

  def log_and_store_cname_params
    Rails.logger.info("All params from Work Schedules controller #{action_name}: #{params[cname]}")
    key = Redis::RedisKeys.key(:work_schedules_controller_params, action_name)
    BaseRedis.sadd(key, params[cname]&.keys)
  end

  def scoper
    Account.current.work_schedules
  end

  def permited_params
    @permited_params ||= params.require(cname).permit(
      :name, :description, :business_calendar_id, members: [:added, :removed]
    )
  end

  def validate_params
    whitelisted = permited_params
    members = whitelisted.delete(:members)
    if members
      whitelisted[:added_members] = whitelisted_users(members[:added]) if members[:added]
      whitelisted[:removed_members] = whitelisted_users(members[:removed]) if members[:removed]
    end
    params[cname] = whitelisted
  end

  def nscname
    :work_schedule
  end

  def whitelisted_users(user_ids)
    Account.current.all_users.technicians.where(id: user_ids).ids + Account.current.all_users.pm_requesters.where(id: user_ids).ids
  end

  def validate_workload_feature
    head :not_found unless Account.current.work_schedule_enabled?
  end
end
