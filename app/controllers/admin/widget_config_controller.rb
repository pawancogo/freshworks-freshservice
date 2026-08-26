# frozen_string_literal: true

class Admin::WidgetConfigController < Admin::AdminController
	include GlobalOnlyModuleValidationConcern

  def index

  end

  def settings
    if update_widget_settings
      head :ok
    else
      render json: { error: :update_failed }, status: :unprocessable_entity
    end
  end

  private

    def update_widget_settings
      account_additional_settings.additional_settings[:feedback_widget_enabled] = params[:feedback_widget_enabled]
      account_additional_settings.save
    end

    def account_additional_settings
      @_account_additional_settings ||= current_account.account_additional_settings_from_cache
    end
end
