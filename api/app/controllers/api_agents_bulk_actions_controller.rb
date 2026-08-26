# frozen_string_literal: true

class ApiAgentsBulkActionsController < ApiApplicationController
  skip_before_action :before_load_object, :load_object, :after_load_object
  before_action :load_objects_for_bulk_update

  def bulk_update
    failed_ids = BulkUserUpdateFailureResponse.get_failed_agents_hash(:bulk_update, { unprivileged_ids: @invalid_ids })
    process_bulk_update(failed_ids)
  end

  private

  def bulk_update_service
    @_bulk_update_service ||= ServiceObjects::User::UserBulkUpdate.new(params[cname], @agents, current_user)
  end

  def process_bulk_update(failed_ids)
    result = bulk_update_service.call
    if !result[:success]
      render_custom_errors(result[:item], true)
    else
      failed_ids[:update_failed][:ids] = result[:item][:update_failed_ids]
      failed_ids_count = failed_ids.map { |_k, v| v[:ids] }.flatten.size
      render_bulk_update_response(failed_ids, failed_ids_count)
    end
  end

  def load_objects_for_bulk_update
    @agents = scoper.where(user_id: params[:ids])
    @invalid_ids = params[:ids] - @agents.map(&:user_id)
  end

  def accessible_permit_keys
    AgentConstants::BULK_UPDATE_PARAMS
  end

  def allowed_permit_action?
    [:bulk_update].include?(action_name.to_sym)
  end

  def scoper
    current_workspace.all_agents.includes(user: [:workload_configs, :work_schedule])
  end

  def permit_params
    params[nscname] = params[nscname].permit(*accessible_permit_keys)
  end

  def render_bulk_update_response(failed_ids = {}, failed_count = 0)
    @response_data = build_response_data(failed_count)
    @response_data.merge!(BulkUserUpdateFailureResponse.get_bulk_error_response(failed_ids)) if failed_count > 0

    render_data(@response_data, status: @response_data.delete(:status))
  end

  def build_response_data(failed_count)
    if failed_count.zero?
      { success: true, status: 200 }
    else
      { success: 'partial', status: 207 }
    end
  end

  def admin_module
    true
  end
end
