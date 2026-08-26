# frozen_string_literal: true

module ApiIntegrations
  class MarketplaceAppHelpersController < ApiApplicationController
    skip_before_action :load_object
    before_action :validate_app_name, only: [:seed_data]
    before_action :set_app_name, only: [:notify_via_email, :account_info]

    SUPPORTED_APPS = %w[amazon_connect zoom_phone risk_assessment].deep_freeze

    def seed_data
      safe_send(params[:app_name])
    end

    def account_info
      @response_data = {
        account_id: current_account.id
      }
      render '/response'
    end

    def notify_via_email
      Marketplace::MarketplaceAppMailer.send_with_sidekiq(:send_marketplace_app_email, notify_via_email_params)
      @response_data = { success: true }
      render '/response'
    end

    private

    SUPPORTED_APPS.each do |app_name|
      define_method app_name do
        SidekiqWorker.enqueue("MarketplaceAppSeeding::#{app_name.classify}Worker".constantize, params)
        head :ok
      end
    end

    def validate_app_name
      head :not_found and return unless SUPPORTED_APPS.include?(params[:app_name])
    end

    def notify_via_email_params
      {
        to: params[:to],
        to_role: params[:to_role],
        subject: params[:subject],
        body: Helpdesk::HtmlSanitizer.clean(params[:body]),
        from: params[:from],
        app_name: @app_name
      }
    end

    def set_app_name
      @app_name = request.headers['HTTP_APP_NAME']
      render_errors(app_name: 'app_not_found') and return if @app_name.blank?
    end
  end
end
