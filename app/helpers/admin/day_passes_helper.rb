module Admin::DayPassesHelper
  include SubscriptionsHelper
  include Admin::DayPassConstants

  def day_pass_display_string(pass)
    content_tag(:span, t('admin.day_passes.index.day_pass_pack', quantity: pass[0], currency: fetch_currency_unit,
      amount: pass[1]))
  end

  def day_pass_activities
    FreshpipeServices::BaseService.new().from_consumer(:activity_serv, DAYPASS_MODULE_NAME, day_pass_activities_args) || []
  end

  def day_pass_activities_args
    args = {
      object_type: DAYPASS_MODULE_NAME,
      object_id: Account.current.id,
      account_id: Account.current.id,
      private_api: true
    }
    args[:since] = params[:start_time].present? ? (params[:start_time].to_i * 1000) : (Account.current.created_at.to_i * 1000)
    args[:before] = (params[:end_time].to_i * 1000) if params[:end_time].present?
    args[:start_token] = params[:start_token] if params[:start_token].present?
    args
  end

  def export_activities_args
    {
      current_user_id: current_user.id,
      display_id: current_account.id,
      human_display_id: current_account.id,
      module_name: DAYPASS_MODULE_NAME,
      sort_order: DAYPASS_EXPORT_SORT_ORDER,
      record_headers: DAYPASS_EXPORT_HEADERS
    }
  end
end
