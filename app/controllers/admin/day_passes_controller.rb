# frozen_string_literal: true
module Admin
  class DayPassesController < Admin::AdminController
    include Admin::DayPassesHelper
    include GlobalOnlyModuleValidationConcern

    before_action :redirect_to_ember, only: [:index], if: -> { request.path == admin_day_passes_path }
    before_action :load_config
    before_action :skip_config_update, only: [:update, :buy_now, :toggle_auto_recharge]
    before_action :set_selected_tab, only: [:index]
    before_action :set_current_workspace, :check_user_workspace

    def index
      dp_price = subscription.retrieve_addon_price(:day_pass)
      @day_pass_amounts = DayPassConfig::VALID_QUANTITIES.map { |pass| [pass, (pass * dp_price).to_i] }
      render_or_redirect(day_pass_config_details.merge({ day_pass_amounts: @day_pass_amounts }))
    end

    def update
      status = validate_params(params[:day_pass_config]) ? @day_pass_config.update(update_params) : false
      response = status ? day_pass_config_details : { success: status }
      render_or_redirect(response)
    end

    def toggle_auto_recharge
      status = @day_pass_config.update(auto_recharge: !@day_pass_config.auto_recharge)
      response = status ? day_pass_config_details : { success: status }
      render_or_redirect(response)
    end

    def buy_now
      if @day_pass_config.buy_now(params[:quantity].to_i.abs, current_user.id, :buy_now)
        response = day_pass_config_details
        flash[:notice] = t('flash.daypass.success', quantity: params[:quantity])
      else
        response = {success: false}
        flash[:error] = t("flash.daypass.ubx_failed")
      end
      render_or_redirect(response)
    end

    def activities
      render_blueprint(day_pass_activities, { view: :activities }, :ok)
    end

    def export_activities
      SidekiqWorker.enqueue(Itil::DayPassActivityExport, export_activities_args)
      render_blueprint({ success: true }, { view: :basic }, :ok)
    end

    private

    def skip_config_update
      return false if subscription.active? && current_account.has_credit_card? && !subscription.not_editable_plan?
      render_or_redirect({ success: false })
    end

    def render_or_redirect(response, view = :basic)
      status = response[:success] ? :ok : :unprocessable_entity
      render_blueprint(response, { view: view }, status)
    end

    def update_params
      params.require(:day_pass_config).permit(:recharge_quantity)
    end

    def day_pass_config_details
      { day_pass_config: @day_pass_config.attributes, success: true }
    end

    def load_config
      @day_pass_config = current_account.day_pass_config
    end

    def subscription
      current_account.subscription
    end

    def set_selected_tab
      @selected_tab = :admin
    end

    def validate_params(params)
      params[:recharge_quantity] = params[:recharge_quantity].to_i.abs
      DayPassConfig::VALID_QUANTITIES.include?(params[:recharge_quantity])
    end

    def redirect_to_ember
      redirect_to Ember::PathConstants::DAY_PASS_PATH
    end

    def render_blueprint(data, options = {}, status)
      render json: Admin::DayPassBlueprint.render_as_json(data, options), status: status
    end
  end
end
