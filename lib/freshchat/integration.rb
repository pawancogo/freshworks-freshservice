# frozen_string_literal: true

module Freshchat
  class Integration
    delegate :domain, to: :app_id_validator

    def initialize(params:)
      @params = params
      @account = Account.current
    end

    def create
      app_id_valid? && installed_application.save
    end

    def update
      installed_application.save
    end

    def app_id_valid?
      return @_app_id_valid if defined?(@_app_id_valid)
      @_app_id_valid = app_id_validator.call
    end

    def update?
      @params["action"].eql? "update"
    end

    def app_id_validator
      @_app_id_validator ||= Freshchat::AppIdValidator.new(params: @params)
    end

    def create_freshchat_params
      @params[:freshchat_account].permit(:app_id, :token, :is_signup)
      @params[:freshchat_account].merge(domain: domain)
    end

    def update_freshchat_params
      @params[:freshchat_account].permit(:portal_widget_enabled, :portal_check, :selected_portals)
    end

    def errors
      if app_id_valid?
        Rails.logger.info("#{Thread.current[:message_uuid]} Error While saving data into database :  #{installed_application.errors.full_messages}")
        I18n.t("js_translations.freshchat.link_error")
      else
        I18n.t("js_translations.freshchat.app_id_or_widget_token_is_incorrect")
      end
    end

    def permitted_params
      update? ? update_freshchat_params : create_freshchat_params
    end

    def installed_application
      Integrations::Application.install_or_update(:freshchat, @account.id,  permitted_params)
    end
  end
end
