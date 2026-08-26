# frozen_string_literal: true

class Project::ApiTasksController < Task::ApplicationController
  include ServiceHelpers::ServiceHandler

  before_action :validate_filter_params, only: [:index]
  skip_before_action :load_objects, :build_object, :load_object, raise: false
  before_action :check_manage_all_privilege, only: [:create, :update, :destroy]
  before_action :is_valid_owner?, only: [:create, :update]
  before_action :forward_request

  def create
    handle_ms_response(201, 400)
  end

  def index
    handle_ms_response(200, 400, paginate: true)
  end

  def show
    handle_ms_response(200, 404)
  end

  def update
    handle_ms_response(200, 400)
  end

  def destroy
    handle_ms_response(204, 400)
  end

  private

    def validate_filter_params
      params.permit(*ApiProjectConstants::TASK_INDEX_FIELDS)
      @filter = Project::TaskFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def validate_params
      params_to_permit = create? ? ApiProjectConstants::TASK_CREATE_FIELDS : ApiProjectConstants::TASK_FIELDS
      params_to_permit |= ApiProjectConstants::TASK_NOTIFY_HASH_FIELD if ParamsHelper.hash_like?(params[cname][:notify])
      params_to_permit |= ApiProjectConstants::TASK_NOTIFY_STRING_FIELD unless ParamsHelper.hash_like?(params[cname][:notify])
      validate_task_params(params_to_permit)
    end

    def validate_task_params(allowed_params)
      params[cname].permit(*allowed_params)
    end

    def check_manage_all_privilege
      if @current_user.privilege?(:manage_all_projects)
        if destroy?
          params[:manage_all_privilege] = true
        else
          params[cname][:manage_all_privilege] = true
        end
      end
    end

    def is_valid_owner?
      if params[cname][:owner_id] && current_account.deactivated_agents_from_cache.detect { |agent| agent.user_id == params[cname][:owner_id] }.present?
        render_errors({owner_id: I18n.t("js_translations.deactivation.agent_msg")}) 
      end
    end

    def feature_name
      :project
    end
end
