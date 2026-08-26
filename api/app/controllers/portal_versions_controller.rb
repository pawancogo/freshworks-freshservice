# frozen_string_literal: true

class PortalVersionsController < ApiApplicationController
  include ActionController::DataStreaming
  include GettingStarted::AccountOnboardingConcern
  skip_before_action :load_object, :load_objects, raise: false
  before_action :check_feature, only: [:show, :draft, :publish, :preview, :reset, :destroy]
  before_action :check_portal_content_for_spam, only: [:draft, :publish]
  before_action :validate_css, :check_api_v1_deprecated, only: [:draft]
  after_action :save_onboarding_progress, only: [:draft, :publish], if: -> { can_save_progress? }
  RESPONSE_PATH = '/response'
  PERMITTED_PARAMS = [ :description, :portal_id, :title, {
    content: [{
      pages: [ :announcement_view, :announcements_home, :article_list, :article_view,
               :pending_approvals, :portal_home, :search_layout, :search_result,
               :solution_category, :solution_home, :submit_ticket, :ticket_list,
               :ticket_view, :user_login, :user_signup ]
    },
    {
      template: [ :custom_css, :footer, :head, :header, :layout, {
        preferences: [ :baseFont, :bg_color, :fontWeightBold, :fontWeightSemibold,
                       :footer_color, :header_color, :headingsColor, :headingsFont,
                       :headingsWeightBold, :headingsWeightSemibold, :linkColor,
                       :linkColorHover, :nav_active, :nav_background, :nav_hover,
                       :nonResponsive, :secondaryColor, :secondaryFont, :secondaryWeightBold,
                       :secondaryWeightSemibold, :textColor ]
      }]
    }, portal: [:name, :logo_url, :linkback_url, :contact_info], translations: {} ]
  }]
  # GET /portal-versions/:id {id: 'draft', 'current', NUMBER }
  def show
    @response_data = version_json
    render RESPONSE_PATH, status: :ok
  end

  # GET /portal-versions/download?portal_id={portal_id}
  def download
    if customized_portal_content.valid?
      send_data customized_portal_content.call, type: 'application/zip', filename: 'customization.zip', disposition: 'attachment'
    else
      render_base_error(:validation_failed, :unprocessable_entity)
    end
  end

  # POST /portal-versions/draft
  def draft
    draft_or_new.assign_attributes(portal_version_params)
    draft_or_new.draft!
    @response_data = draft_or_new.draft.as_blueprint(view: :show, root: 'portal_version', 'id' => 'draft')
    render RESPONSE_PATH, status: :ok
  end

  # POST /portal-versions/publish
  def publish
    if publish_service.call
      cookies.delete(:try_it_out)
      @response_data = portal.reload.current_version.as_blueprint(view: :show, root: 'portal_version')
      render RESPONSE_PATH, status: :ok
    else
      render_base_error(:draft_not_present, :not_found)
    end
  end

  # PUT /portal-versions/preview
  def preview
    portal.preview!
    head :no_content
  end

  def destroy
    if params[:id].eql?('draft')
      draft_version.try(:discard_draft)
    else
      return render_base_error(:cannot_destroy, :unprocessable_entity) if version.current?
      version.destroy
    end
    head :no_content
  end

  # PUT /reset?portal_id=1
  def reset
    if reset_service.call
      head :no_content
    else
      render_base_error(:invalid_reset_option, :unprocessable_entity)
    end
  end

  private

  def customized_portal_content
    @_customized_portal_content ||= PortalCustomization::ContentDownloader.new(params: params)
  end

  # before action hooks
  def check_feature
    return if feature_present?
    render_base_error(:require_feature, :forbidden, feature: :portal_designer)
  end

  def validate_css
    return if custom_css.blank?
    options = Compass.configuration.to_sass_engine_options.merge(syntax: :scss, always_update: true, style: :compact)
    Sass::Engine.new(custom_css, options).render
  rescue StandardError => error
    render_base_error(error.to_s, :unprocessable_entity)
  end

  def check_portal_content_for_spam
    render_base_error(check_spam.errors, :forbidden) if check_spam.errors.present?
  end

  def check_api_v1_deprecated
    return unless api_v1_deprecation_service.deprecated?
    render_data({ message: I18n.t('flash.portal.update.api_v1_restricted_error'), api_v1_deprecated: true }, status: :unprocessable_entity)
  end

  # before action hooks

  def feature_present?
    portal.try_it_out! if !portal.allow_portal_designer? && account.try_portal_designer_erm?
    current_account.features?(:layout_customization)
  end

  def publish_service
    @_publish_service ||= Portal::Version::Publish.new(portal: portal, params: portal_version_params)
  end

  def reset_service
    @_reset_service ||= Portal::Version::Reset.new(portal: portal, params: params)
  end

  def custom_css
    params.dig(:portal_version, :content, :template, :custom_css)
  end

  def portal_version_params
    params.require(:portal_version).permit(PERMITTED_PARAMS)
  end

  def version_json
    version.as_blueprint(view: :show, root: :portal_version, id: params[:id])
  end

  def scoper
    portal.versions
  end

  def version
    @_version ||= params[:id].eql?('draft') ? user_current_version : scoper.find(params[:id])
  end

  def portal
    @_portal ||= begin
      params[:portal_id] ? current_account.portals.find_by(id: params[:portal_id]) : current_account.main_portal
    end
  end

  def current_version
    portal.current_version
  end

  def draft_or_new
    @draft_or_new ||= draft_version || portal.versions.new
  end

  def draft_version
    portal.versions.new.draft
  end

  def user_current_version
    @_user_current_version ||= (draft_version || current_version || default_version)
  end

  def default_version
    Portal::Version.default_version(portal)
  end

  def check_spam
    @_check_spam ||= Portal::CheckSpam.new(params: params)
  end

  def api_v1_deprecation_service
    @_api_v1_deprecation_service ||= Portal::ApiV1Deprecation::Versioned.new(params: portal_version_params)
  end
end
