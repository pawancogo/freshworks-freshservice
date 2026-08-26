# frozen_string_literal: true
module Integrations
  class ZoomController < ApplicationController
    before_action :validate_feature
    before_action :failure_render, only: :install, if: -> { params[:error_code].present? }
    before_action :valid_request?, :build_object, only: :install
    before_action :load_object, only: :uninstall

    ERROR = {
      'already_linked' => 'integrations.zoom.already_linked',
      'access_denied' => 'integrations.zoom.oauth_incomplete',
      'unknown' => 'integrations.zoom.unknown'
    }
    ERROR.default = 'integrations.zoom.unknown'

    def oauth
      # Store reauthorization flag in session for the OAuth flow
      is_reauth = params[:reauthorize].present?
      session[:zoom_reauthorize] = params[:reauthorize] if is_reauth
      session[:zoom_target_version] = params[:target_version] if params[:target_version].present?
      redirect_to zoom_oauth2_url
    end

    def install
      account_id = current_account.id
      if @item.save
        success_render
        clear_reauthorization_session
      else
        Rails.logger.error "Installation/reauthorization failed - Account: #{account_id}: #{@item.errors.full_messages}"
        failure_render
      end
    end

    def uninstall
      @item.destroy
      head :no_content
    end

    private

    def valid_request?
      account_id = current_account.id

      return if zoom_app.nil?

      return if reauthorization_request?

      Rails.logger.info "valid_request? - Account: #{account_id} - Existing Zoom app found and not reauth, blocking request"
      clear_reauthorization_session
      flash[:error] = I18n.t('integrations.zoom.installed_app_already_present')
      redirect_to '/a/admin/collaborate'
    end

    def application
      @application ||= Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:zoom])
    end

    def build_object
      if reauthorization_request?
        # Reload to get the latest config in case webhook updated it
        @item = current_account.installed_app_data(:zoom)

        current_version = @item.configs[:app_version]
        target_version = session[:zoom_target_version]
        account_id = current_account.id

        Rails.logger.info "[ZOOM_REAUTH] build_object - Account: #{account_id}, current_version: #{current_version}, target_version: #{target_version}"

        @item.configs[:install_status] = :in_progress if version_needs_update?(current_version, target_version)
      else
        # fresh install
        @item = current_account.installed_applications.build(application: application, configs: configs)
      end
    end

    def load_object
      @item = current_account.installed_app_data(:zoom) || raise(ActiveRecord::RecordNotFound)
    end

    def configs
      { install_status: :in_progress }
    end

    def zoom_oauth2_url
      Communication::Channels::Zoom::OauthUrlGenerator.new(request_id: request.uuid,
                                                                            host: request.host,
                                                                            redirect_url: params[:redirect_url]).call
    end

    def success_render
      is_reauth = reauthorization_request?

      if is_reauth
        flash[:info] = I18n.t('integrations.zoom.reauthorization_success')
      else
        flash[:info] = I18n.t('integrations.zoom.installation_success')
      end

      redirect_to '/a/admin/collaborate'
    end

    def failure_render
      clear_reauthorization_session
      flash[:error] = I18n.t(ERROR[params[:error_code]])
      redirect_to '/a/admin/collaborate'
    end

    def validate_feature
      return if current_account.zoom_integration?
      clear_reauthorization_session
      render json: { error: :zoom_feature_not_enabled }, status: :forbidden
    end

    def reauthorization_request?
      session[:zoom_reauthorize].present?
    end

    def clear_reauthorization_session
      session.delete(:zoom_reauthorize)
      session.delete(:zoom_target_version)
    end

    def zoom_app
      @zoom_app ||= current_account.installed_app_data(:zoom)
    end

    def version_needs_update?(current, target)
      return false if target.blank? # Can't update without target version
      return true if current.blank? # No current version means update needed

      begin
        Gem::Version.new(current.to_s) < Gem::Version.new(target.to_s)
      rescue ArgumentError => e
        # Fallback to string comparison if versions are not valid semantic versions
        account_id = current_account.id
        Rails.logger.warn "[ZOOM_REAUTH] Invalid version format - Account: #{account_id}, current: #{current}, target: #{target}, error: #{e.message}"
        current.to_s != target.to_s
      end
    end
  end
end
