class Admin::PagesController < Admin::AdminController
  include Portal::TemplateActions

  before_action :check_feature
  before_action :portal_page_label, only: [:edit, :update, :soft_reset]
  before_action :build_or_find, :get_raw_page, only: [:edit, :update]
  before_action :check_portal_page_content_for_spam, :check_api_v1_deprecated, only: [:update]

  before_action(only: [:update]) do |c|
    c.send(:liquid_syntax?, c.request.params[:portal_page][:content]) unless current_account.support_v2_enabled?
  end

  layout false

  def update
    @portal_page.attributes = pages_params

    @portal_template.cache_page(@portal_page_label, @portal_page)

    if params[:publish_button]
      @portal_template.publish!
      flash[:notice] = t("admin.portal_settings.flash.portal_published_success")
    else
      flash[:notice] = t("admin.portal_settings.flash.portal_page_saved") unless params[:preview_button]
    end
    get_raw_page
    respond_to do |format|
      format.html { 
        set_preview_and_redirect(get_redirect_portal_url) if params[:preview_button]
      }
      format.js
    end
  end

  def soft_reset
    build_or_find
    @portal_template.clear_page_cache!(@portal_page_label)
    flash[:notice] = t("admin.portal_settings.flash.portal_page_reset")
    redirect_to admin_portal_template_path(@portal)
  end

  private

    def portal_page_label
      page_type = params[:page_type] || params[:portal_page][:page_type]
      @portal_page_label = Portal::Page.page_token_by_key[page_type.to_i]
    end

    def build_or_find
      page_type = params[:page_type] || params[:portal_page][:page_type]

      @portal_page_label = Portal::Page.page_token_by_key[page_type.to_i]
      # Restricted page object will throw errors
      if(Portal::Page::RESTRICTED_PAGES.include?(@portal_page_label) || @portal_page_label.blank?)
        flash[:warning] = t('flash.general.access_denied')
        redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      end
      @portal_template = scoper.fetch_template.get_draft || scoper.fetch_template
      @portal_page = @portal_template.page_from_cache(@portal_page_label) ||
                      @portal_template.fetch_page_by_type(page_type) || 
                      @portal_template.pages.new( :page_type => page_type )
    end


    def get_raw_page
      if @portal_page[:content].nil?
        @from_cache = false
        @show_raw_liquid = true
        @portal_page[:content] = current_account.support_v2_enabled? ? File.read(@portal_page.default_page) : render_to_string(template: @portal_page.default_page.sub('.portal', ''), handlers: [:portal])
      else
        @from_cache = true
      end
    end

    def get_redirect_portal_url
      Portal::PreviewRedirect.new(page_label: @portal_page_label).call
    end

    def check_portal_page_content_for_spam
      # Regex to match the content which starts with script and ends with script
      # checks for the account created within last 30 days and Not whitelisted from SPAM
      return if check_spam.errors.blank?
      flash[:error] = check_spam.errors
      respond_to do |format|
        format.html do
          redirect_to get_redirect_portal_url
        end
        format.js { render :update, formats: [:rjs] }
      end
    end

    def check_api_v1_deprecated
      return unless api_v1_deprecation_service.deprecated?
      flash[:error] = t('flash.portal.update.api_v1_restricted_error')
      respond_to do |format|
        format.any(:html, :js) { render template: '/admin/pages/update', layout: false, status: :unprocessable_entity }
      end
    end

    def check_spam
      @_check_spam ||= Portal::CheckSpam.new(params: params)
    end

    def check_feature
      return if layout_customization_allowed?
      flash[:error] = t('flash.general.access_denied')
      respond_to do |format|
        format.js { render :update }
      end
    end

    def layout_customization_allowed?
      current_account.features?(:layout_customization)
    end

  def pages_params
    params.require(:portal_page).permit(:page_type, :content)
  end
end