class Theme::SupportController < ThemeController
	# Cache key for helpdesk file detecting change in file updated time
	THEME_URL = "#{Rails.root}/public/src/portal/portal.scss"
	THEME_VERSION = Portal::APP_CACHE_VERSION

	# Precautionary settings override
	THEME_ALLOWED_OPTS = %w( 	bg_color header_color tab_color tab_hover_color
								help_center_color footer_color btn_background btn_primary_background 
								baseFont baseFontFamily headingsFontFamily textColor headingsFont 
								headingsColor linkColor linkColorHover inputFocusRingColor nonResponsive )

	caches_action :index, cache_path: :cache_key, expires_in: 14.days.to_i, if: :render_from_cache?

  protected

  def theme_load_path
    @theme_load_path ||= "#{Rails.root}/public/src/portal"
  end

	private

    def scoper
      @_scoper ||= begin
        current_portal.allow_portal_designer? ? portal_customization.theme_scoper : default_customization.theme_scoper
      end
    end

    def default_customization
      Support::PortalCustomization::Default.new(
        params: params,
        portal: current_portal
      )
    end

    def portal_customization
      @current_portal = current_account.portals.find(params[:portal_id]) if child_portal_preview?
      Support::PortalCustomization.new(
        params: params,
        portal: current_portal
      ).call
    end

    def child_portal_preview?
      controller_path.eql?('theme/support_v2') && params[:portal_id] && current_portal.id != params[:portal_id].to_i
    end

  # Don't cache the preview as it may be different for various people
  # Checking if the v is valid to avoid https://freshworks.freshrelease.com/ws/FS/tasks/FS-170605
  def render_from_cache?
    params[:preview].blank? && params[:v].eql?(portal_theme_version)
  end

  def portal_theme_version
    Support::PortalCustomization.new(params: params, portal: current_portal).call.theme_version
  end

  def set_http_cache_headers
    expires_in 14.days.to_i, public: true
  end
end
