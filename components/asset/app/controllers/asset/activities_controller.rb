# frozen_string_literal: true
class Asset::ActivitiesController < Asset::ApplicationController
  before_action :validate_export_privilege, only: :export_activities
  def export_activities
    args = {
      display_id: @item.display_id,
      human_display_id: @item.display_id,
      since: (@item.created_at.to_f * 1000).to_i,
      before: (Time.now.utc.to_f * 1000).to_i,
      module_name: :asset
    }
    args = filtering_params(args, params) if current_account.asset_activity_filter? && params['filter']
    SidekiqWorker.enqueue(Itil::ActivityExport, args)
    render_data({ success: true }, status: :accepted)
  end

  private

  def filtering_params(args, params)
    activity_params = Cmdb::AssetActivities.new(@config_item, params)
    args[:since] = activity_params.from_time || (@item.created_at.to_f * 1000).to_i
    args[:before] = activity_params.to_time || (Time.now.utc.to_f * 1000).to_i
    args[:actor] = activity_params.actor_array
    args[:cond] = activity_params.cond
    args[:filtered_activity] = activity_params.filtered_activity
    args
  end

  def scoper
    current_account.config_items
  end

  def load_object
    @item = scoper.permissible(current_user).find_by(display_id: params[:id])
    log_and_render_404 and return unless @item
  end

  def validate_export_privilege
    access_denied and return unless Cmdb::ExportCiRoleValidation.new.valid?(@item.workspace_id)
  end
end
