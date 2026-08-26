# frozen_string_literal: true
# a11y - Accessibility shortform

class Support::V2::BaseController < ApplicationController
  helper_method :child_portal_preview?
  skip_before_action :check_privilege, :check_account_restriction
  before_action :handle_portal_designer
  before_action :set_portal
  before_action :handle_try_it_out
  before_action :require_login

  include ::SupportV2Response
  include Support::V2::ResponseRenderer
  include Support::V2::AgentRedirect
  include Support::V2::Pagination
  private

  # Filters That render or redirects
  def handle_portal_designer
    return unless designer_page?
    @portal = @current_portal = current_account.portals.find(params[:portal_id]) if child_portal_preview?
    I18n.locale = @current_portal.language
  rescue StandardError => e
    Rails.logger.info("Portal Designer exception #{e.to_s}")
  end

  def set_portal
    @is_support_portal = true
    current_portal.make_current
  end

  def handle_try_it_out
    return if current_portal.try_it_out? || !html_request?
    Portal::Version::TryItOut::CookieService.new(cookies: cookies, portal: current_portal).clear_cookie
  end

  def require_login
    return if current_user
    store_location
    unauthorized(message: "You must be logged in to perform this action")
  end
  alias_method :store_location_and_unauthorized, :require_login

  def check_feature(feature_name)
    forbidden(message: "Feature #{feature_name} does not exist") unless portal_features.include?(feature_name)
  end

  def check_portal_scope(feature)
    require_user unless allowed_in_portal?(feature)
  end
  # Filters that renders or redirects

  def html_request?
    request.format.html?
  end

  def child_portal_preview?
    return @child_portal_preview if defined?(@child_portal_preview)
    @child_portal_preview = (designer_page? && current_portal.id != params[:portal_id].to_i)
  end

  def designer_page?
    return @designer_page if defined?(@designer_page)
    @designer_page = params['designer'] && current_user&.privilege?(:admin_tasks) && URI(request.referer.to_s).path.include?("a/portals/#{params[:portal_id]}/customise")
  end

  def choose_layout
    SUPPORT_V2_LAYOUT
  end

  def portal_features
    @_portal_features ||= Support::PortalFeatures.list
  end

  def preview?
    return @_preview if defined?(@_preview)
    @_preview = current_user&.agent? && params[:preview].eql?('true')
  end

  def set_cache_buster
    response.headers['Cache-Control'] = 'no-store, max-age=0'
  end

  def accessible_in_portal?(category_id:)
    WorkspaceStrategies::Helpers::Solution.fetch(:accessible_in_portal?, current_portal, category_id)
  end
end
