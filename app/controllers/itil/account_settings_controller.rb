class Itil::AccountSettingsController < ApplicationController
  include Demo::RestrictActions
  include AccountMode::AccountModeHelper

  before_action { |c| c.requires_feature :msp_enable }
  before_action :access_denied, only: [:enable_msp_plugin, :show_msp_details, :mode_switch_details], if: -> { current_account.business_agent_type_addon? || current_account.esm_cloud_type? }
  before_action :access_denied, only: [:enable_msp_plugin, :disable_msp_plugin, :show_msp_details, :mode_switch_details], if: -> {
      multi_account_msp_enabled? || current_account.freshid_v2_migration_in_progress? || !(params[:esm]&.eql?('true'))
  }
  before_action :access_denied, only: [:enable_msp_plugin, :disable_msp_plugin, :mode_switch_details], if: -> { (current_account.has_sandbox? || current_account.is_sandbox?) }

  def enable_msp_plugin
    if !current_account.features_included?(:msp_plugin)
      multiportal_feature_enabled = current_account.multiple_portals_feature_enabled?
      if multiportal_feature_enabled && current_account.portals.count > 1
        precheck = AccountMode::EsmToMsp.new(current_account).precheck
        return render_account_mode_switch_failed(esm: params[:esm]&.eql?('true'), precheck: precheck, error_message: 'account_settings.msp_enable_error') if precheck[:applicable] && !precheck[:valid]
      end
      if current_account.add_feature(:msp_plugin)
        flash[:notice] = t("account_settings.#{params[:esm]&.eql?('true') ? 'esm_' : ''}msp_enable") unless current_account.esm_multiple_portals_itsm?
        current_account.enable_freshid_phase3! if current_account.freshid_v2_key_exists?
        current_account.process_msp_to_freshid_v2_migration(true) unless current_account.freshid_phase3_enabled?
        AccountMode::EsmToMsp.new(current_account).call if params[:esm]&.eql?('true') && multiportal_feature_enabled
        # for esm accounts, have to soft delete all the workspace expect primary and covert to single workspace mode account
        convert_to_single_workspace_mode
        # TODO: Restricted_Group_Cleanup
        enable_acl_pro_features
        handle_journeys_feature(true)
        return render json: { success: true } if params[:esm]&.eql?('true')
      else
        return render json: { success: true } if params[:esm]&.eql?('true')
        flash[:notice] = t("account_settings.msp_enable_error")
      end
    else
      return render json: { success: false } if params[:esm]&.eql?('true')
      flash[:notice] = t("account_settings.msp_already_present")
    end
    redirect_to account_url
  end

  def disable_msp_plugin
    multiportal_feature_enabled = current_account.multiple_portals_feature_enabled?
    if multiportal_feature_enabled
      precheck = AccountMode::MspToEsm.new(current_account).precheck
      return render_account_mode_switch_failed(esm: params[:esm]&.eql?('true'), precheck: precheck, error_message: 'account_settings.msp_to_itsm_too_many_portals') unless precheck[:allowed]
    end
    current_account.disable_msp
    # TODO: Restricted_Group_Cleanup
    SidekiqWorker.enqueue(Billing::Features::RemoveFeaturesWorker, { account_id: current_account.id, current_user_id: User.current.id, features_list: ["secret_groups"]}) unless current_account.restricted_groups_in_secondary_workspaces?
    handle_journeys_feature(false)
    flash[:notice] = t("account_settings.#{params[:esm]&.eql?('true') ? 'esm_' : ''}msp_disable") unless current_account.esm_multiple_portals_itsm?
    return render json: { success: true } if params[:esm]&.eql?('true')
    redirect_to account_url
  end

  def show_msp_details
    if current_account.features_included?(:msp_plugin)
      render "service_desk_details"
    else
      render "msp_details"
    end
  end

  # ITSM → MSP pre-check: same rules as enable_msp_plugin (solution categories + secondary portal login).
  def mode_switch_details
    payload = AccountMode::EsmToMsp.new(current_account).precheck
    render json: { success: true }.merge(payload), status: :ok
  end

  private

  def convert_to_single_workspace_mode
    workspaces_except_gl_and_pri = current_account.workspaces.visible_ws_except_global_and_primary
    workspaces_except_gl_and_pri.each do |workspace|
      workspace.update(name: "#{workspace.name}_#{workspace.display_id}", state: Workspace::WORKSPACE_STATE[:archived])
      workspace.enqueue_delete_job
    end
    SidekiqWorker.enqueue(SingleWorkspaceMigration, { current_account_id: current_account.id, acts_as_tenant: true })
    enable_single_workspace_mode
  end

  def enable_acl_pro_features
    current_account.add_feature(:secret_groups) unless current_account.features_included?(:secret_groups)
    current_account.add_feature(:agent_assignability) unless current_account.features_included?(:agent_assignability)
    current_account.add_feature(:advanced_access_control) unless current_account.features_included?(:advanced_access_control)
    current_account.clear_account_features_cache
  end

  def enable_single_workspace_mode
    current_account.account_additional_settings.update_additional_settings({single_workspace_mode: true})
  end

  def handle_journeys_feature(msp_enabled)
    if msp_enabled && current_account.features_included?(:journeys)
      current_account.remove_feature(:journeys)
    elsif [:pro, :enterprise].include?(current_account.plan_name)
      current_account.add_feature(:journeys) unless current_account.features_included?(:journeys)
    end
    current_account.clear_account_features_cache
  end
end
