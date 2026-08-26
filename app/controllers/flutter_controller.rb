# frozen_string_literal: true
class FlutterController < ApplicationController
  helper_method :flutter_path, :account_details

  skip_before_action :check_privilege

  before_action :check_mobile_requesters

  def index
    if params[:path].present?
      custom_path = request.fullpath.sub('/f/', '')
      redirect_to flutter_path("mobileflutter/#{custom_path}")
    else
      render layout: false
    end

  end

  def flutter_path(path = nil)
    flutter_path_sample = "#{$flutter_asset_host_url_https.sample}"
    path = path.nil? ? '' : "#{path}"
    return "#{flutter_path_sample}/mobileflutter/#{AppConfig[:flutter_commit_hash]}/#{path}"
  end

  def account_details
    return { account: { full_domain: @current_account.full_domain }}
  end

  private

  def check_mobile_requesters
    render_404 unless is_native_mobile? && !@current_user&.agent?
  end
end
