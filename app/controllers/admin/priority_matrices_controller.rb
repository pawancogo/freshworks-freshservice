class Admin::PriorityMatricesController < Admin::AdminController

  before_action { |c| c.requires_feature :priority_matrix }
  # todo: BA flag cleanup, below callback checks for account feature too.
  before_action { |c| c.safe_send(:require_workspace_feature, :priority_matrix) }
  before_action :scoper
  before_action :check_incident_enabled_workspace, only: [:update, :toggle_feature, :toggle_auto_ticket_impact_feature]

  def update
  	if scoper.enabled && @priority_matrix.update_attribute(:priority_values, params[:priority_matrix])
      flash[:notice] = I18n.t('priority_matrix.settings_saved')
    else
      flash[:notice] = @priority_matrix.errors
    end
    render partial: "flash_message", locals: { render: true }
  end

  def toggle_feature
  	if params[:is_active].to_bool
      if @priority_matrix.update_attribute(:enabled, true)
        unless current_account.urgency_impact_present?
          begin
            Helpdesk::TicketField.create_urgency_impact_fields_for_ticket(current_account) 
            set_urgency_impact_redis_key
          rescue => e
            NewRelic::Agent.notice_error(e,{:custom_params => {:account_id => current_account.id}})
          end
        end
        flash[:notice] = I18n.t('priority_matrix.enabled')
      else
        flash[:notice] = @priority_matrix.errors
      end
      render partial: "flash_message", locals: { render: false }
  	else
      if @priority_matrix.update_attribute(:enabled, false)
        flash[:notice] = I18n.t('priority_matrix.disabled')
      else
        flash[:notice] = @priority_matrix.errors
      end
      render partial: "flash_message", locals: { render: false }
  	end
  end

  def toggle_auto_ticket_impact_feature
    @priority_matrix.update({impact_switch: params[:is_active].to_bool})
    head :ok
  end

  private

  def scoper
	  @priority_matrix = Workspace.current.priority_matrix_values_from_cache
  end

  def set_urgency_impact_redis_key
    key = Itil::RedisKeys::URGENCY_IMPACT_KEY % {:account_id => current_account.id}
    set_tickets_redis_key(key, true, false) # Setting false so as to not set expiry period for the redis key
  end

  def check_user_workspace
    access_denied if WorkspaceStrategies::Helpers::PriorityMatrix.fetch('accessible_workspace?')
  end

  def allowed_to_access?
    return super
    return true if current_user.privilege?(:admin_tasks)
    false
  end

  def check_incident_enabled_workspace
    head :forbidden if !Workspace.current.incident_enabled?
  end
end
