module Portal::TemplateActions
  include Redis::PortalRedis

  private

	# setting portal
	def scoper
      @portal ||= current_account.portals.find_by(id: params[:portal_id])# || current_portal
  end

  def syntax_rescue
    yield
    rescue Exception => e
      flash[:error] = e.to_s
      respond_to do |format|
        format.html { 
          redirect_to support_home_path and return
        }
        format.js { render "update" and return }
      end
  end

  # Liquid validation
  def liquid_syntax?(liquid_data)
    syntax_rescue { Liquid::Template.parse(liquid_data) }
  end

  # css validation
  # [GENERAL] - need to revisit this!! - will take hours.
  def css_syntax?(custom_css)
    _options = Compass.configuration.to_sass_engine_options.merge(:syntax => :scss, 
        :always_update => true, :style => :compact)
    _options[:load_paths] << "#{Rails.root}/public/src/portal"

    syntax_rescue { Sass::Engine.new("@import \"lib/settings\"; #{custom_css}", _options).render }
  end

  def set_try_it_out_cookie
    return if current_portal.id != scoper.id
    try_it_out_cookie_service.set_cookie
  end

  def try_it_out_cookie_service
    @try_it_out_cookie_service ||= Portal::Version::TryItOut::CookieService.new(portal: scoper, cookies: cookies)
  end

  def clear_preview_session
    try_it_out_cookie_service.clear_cookie
    scoper.clear_preview_and_try_it_out!
  end

  def set_preview_session(preview_url)
    try_it_out_cookie_service.clear_cookie if current_portal.id.eql?(scoper.id)
    scoper.preview!(preview_url: preview_url)
  end

  def set_preview_and_redirect(preview_url)
    set_preview_session(preview_url)
    redirect_preview(preview_url)
  end

  def redirect_preview(preview_url)
    url_params = current_account.support_v2_enabled? ? { preview_url: preview_url } : {}
    if current_portal == @portal
      redirect_url = support_preview_path(url_params)
    else
      url_params[:host] = @portal.host
      redirect_url = support_preview_url(url_params)
    end
    redirect_to redirect_url and return
  end

  def api_v1_deprecation_service
    @_api_v1_deprecation_service ||= Portal::ApiV1Deprecation::Legacy.new(params: params)
  end
end
