class Admin::TemplatesController < Admin::AdminController  
  include GlobalOnlyModuleValidationConcern
  include Portal::TemplateActions

  before_action :check_feature, only:[:update, :soft_reset]
  before_action :build_objects,  only: [:show, :update, :soft_reset, :restore_default, :publish]
  before_action :clear_preview_session, only: [:show, :clear_preview]
  before_action :default_liquids, only: :show
  before_action :check_portal_content_for_spam, :validate_css, :check_api_v1_deprecated, only: [:update]
  before_action :validate_liquid, only: [:update], unless: -> { Account.current.support_v2_enabled? }

  LAYOUT_UPDATE_KEYS = %w[header footer head layout]
  def show
    @portal = @portal_template.portal    
  end

  def publish
    @portal_template.publish!
    flash[:notice] = t("admin.portal_settings.flash.portal_published_success")
    redirect_to admin_portal_template_path( @portal ) and return
  end

  def restore_default
    @portal_template.reset_to_default
    flash[:notice] = t("admin.portal_settings.flash.portal_reset_success")
    redirect_to admin_portal_template_path( @portal ) and return
  end

  def update
    # Merging preferences as it may be used in multiple forms
    if params[:portal_template][:preferences].present?
      sanitize_preferences
      params[:portal_template][:preferences] = @portal_template.preferences.merge(params[:portal_template][:preferences])
    end

    @portal_template.attributes = template_params

    @portal_template.draft!

    if params[:publish_button]
      @portal_template.publish!
      flash[:notice] = t("admin.portal_settings.flash.portal_published_success")
    else
      flash[:notice] = t("admin.portal_settings.flash.portal_saved_success") unless params[:preview_button]
    end

    respond_to do |format|
      format.html { 
        if params[:preview_button]
          set_preview_and_redirect(support_home_path)
        end
      }
      format.js
    end
  end  

  def clear_preview
    render html: "success"
  end

  def soft_reset
    properties = params[:portal_template]
    @portal_template.soft_reset!(properties)
    flash[:notice] = t("admin.portal_settings.flash.portal_reset_success")
    redirect_to "#{admin_portal_template_path( @portal )}##{properties[0]}"
  end                                                          

  # POST /admin/portal/:portal_id/template/try-it-out
  def try_it_out
    if !current_account.try_portal_designer_erm?
      flash[:notice] = t('flash.agents.restricted_error_msg')
      return redirect_back(fallback_location: root_url)
    end
    try_it_out_mode.call
    set_try_it_out_cookie
    redirect_to "/a/portals/#{scoper.id}/customise"
  end

  private

    # Filters that renders or redirects

    def check_portal_content_for_spam
      return if check_spam.errors.blank?
      flash[:error] = check_spam.errors
      respond_to do |format|
        format.html { redirect_to admin_portal_template_path( @portal ) }
        format.js { render :update, formats: [:rjs] }
      end
    end

    def check_api_v1_deprecated
      return unless api_v1_deprecation_service.deprecated?
      flash[:error] = t('flash.portal.update.api_v1_restricted_error')
      respond_to do |format|
        format.any(:html, :js) { render template: '/admin/templates/update', layout: false, status: :unprocessable_entity }
      end
    end

    def validate_css
      css_syntax?(params[:portal_template][:custom_css]) if params[:portal_template][:custom_css]
    end

    def validate_liquid
      Portal::Template::TEMPLATE_MAPPING_FILE_BY_TOKEN.detect do |key, _file|
        liquid_syntax?(params[:portal_template][key.to_sym]).nil?
      end
    end
    # Filters that renders or redirects

    def try_it_out_mode
      @try_it_out_mode ||= Portal::Version::TryItOut.new(portal: scoper)
    end

    def build_objects
      @portal_template = scoper.fetch_template.get_draft || scoper.fetch_template
    end

    def default_liquids
      @show_raw_liquid = true
      Portal::Template::TEMPLATE_MAPPING.each do |template|
        @portal_template[template[0]] = load_default_from_file(template) if @portal_template[template[0]].nil?
      end
    end

    def load_default_from_file(template_mapping)
      return render_to_string(file: template_mapping[2], layout: false) if current_account.support_v2_enabled?
      render_to_string(partial: template_mapping[1].sub('.portal', ''), handlers: [:portal])
    end

    def sanitize_preferences
      pref = @portal_template.default_preferences.keys - Portal::Template::NON_COLOR_PREFERENCES
      preferences = params[:portal_template][:preferences]
      preferences.each do |key, value|
        col = key.to_sym
        if pref.exclude?(col)
          preferences[col] = RailsFullSanitizer.sanitize(value) if value.is_a?(String)
          next
        end
        preferences.delete(col) unless value =~ Portal::HEX_COLOR_REGEX
      end
    end

    def check_spam
      @_check_spam ||= Portal::CheckSpam.new(params: params)
    end

    def check_feature
      # Either higher plans or only (preferences, custom_css) updates allowed
      return if layout_customization_allowed?
      flash[:error] = t('flash.general.access_denied')
      respond_to do |format|
        format.js { render :update }
      end
    end

    def layout_customization_allowed?
      current_account.features?(:layout_customization) || !layout_update?
    end

    def layout_update?
      # Checks whether the request params contains any of the portal layout update params
      (params[:portal_template].keys & LAYOUT_UPDATE_KEYS).present?
    end

  def template_params
    permitted = [preferences: {}]
    permitted.push(LAYOUT_UPDATE_KEYS) if current_account.features?(:layout_customization)
    permitted.push(:custom_css) if current_account.features?(:css_customization)
    params.required(:portal_template).permit(permitted)
  end
end
