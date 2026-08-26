class SupportController < ApplicationController

  skip_before_action :check_privilege, :check_account_restriction
  before_action :portal_context
  rescue_from ArgumentError, with: :argument_error_handler
  
  include Redis::RedisKeys
  include Redis::PortalRedis

  caches_action :show, :index, :new,
  :if => proc { |controller|
    controller_name = controller.controller_name
    controller.cache_enabled? && 
    !controller.send(:current_user) && 
    !controller_name.eql?('activations') &&
    !controller_name.eql?('search') &&
    !controller_name.eql?('login') &&
    !controller_name.eql?('feedback_widgets') &&
    controller.send('flash').keys.blank?
  }, 
  :cache_path => proc { |c| 
    Digest::SHA2.hexdigest("#{c.send(:current_portal).cache_prefix}#{c.request.fullpath}")
  },
  expires_in: 7.days.to_i
  
  # maintaining because mobihelp tickets controller overrides this method
  def cache_enabled?
    true
  end

  def load_agent_actions(path, priv)
    @agent_actions = []
    @agent_actions <<   { :url => "#{path}",
                          :label => t('portal.preview.view_on_helpdesk'),
                          :icon => "preview" } if privilege?(priv)
    @agent_actions
  end

  def argument_error_handler(exception)
    Rails.logger.error("Exception occurred: #{exception.message}")
    Rails.logger.info(exception.backtrace)
    respond_to do |format|
      format.html do
        flash[:error] = t(:'support.errors.invalid_input')
        redirect_back(fallback_location: root_path)
      end
      format.json do
        render json: { errors: { base: [t(:'support.errors.invalid_input')] } }, status: :unprocessable_entity
      end
    end
  end

  def agent_qualify_for_day_pass?
    current_user && ((current_user.agent? && !qualify_for_day_pass?) || current_user.day_pass_granted_on)
  end

  protected


    def set_portal_page page_token
      # Set page flash message
      page_message
      
      # Name of the page to be used to render the static or dynamic page
      @current_page_token = page_token.to_s

      # Setting up meta information for the current page
      page_meta page_token
      
      # Setting up current_tab based on the page type obtained
      current_tab page_token
      
      @skip_liquid_compile = false
      
      # Setting up page layout variable
      process_page_liquid page_token

      # Setting dynamic header, footer, layout and misc. information
      process_template_liquid

      # TODO-RAILS3 need to check this
      @skip_liquid_compile = true # if active_layout.present?
    end

    def preview?
      current_portal.preview?
    end

  private

    def portal_context
      @portal ||= current_portal
      @preview = preview?
      @portal_template = @portal.fetch_template
      @current_path = request.path
      @is_support_portal = true

      # !!! Dirty hack Pointing the http_referer to support home if it is in preview mode
      request.env["HTTP_REFERER"] = support_home_url if @preview
    end
    
    # Flash message for the page   
    # The helper method can be found in SupportHelper class      
    def page_message
      output = []
      output << %( <div class="alert alert-with-close notice" id="noticeajax" style="display:none;"></div> )
      [:notice, :warning, :error].collect do |type| 
        if flash[type]
          output << %( <div id="#{type}" class="alert alert-page alert-#{type}"> )
          output << %( <button type="button" class="close" data-dismiss="alert">&times;</button> )
          output << flash[type]
          output << %( </div> )
          flash[type] = nil
        end
      end
      flash.discard
      @page_message ||= output.join(" ")
    end
    
    def page_meta page_token
      @page_meta ||= { :title => @page_title || t("portal_meta.titles.#{page_token}") || t('support_title'),
                       :description => @page_description,
                       :keywords => @page_keywords,
                       :canonical => @page_canonical }
                       
      @meta = HashDrop.new( @page_meta )
    end

    def process_page_liquid(page_token)      
      partial = Portal::Page::PAGE_FILE_BY_TOKEN[:v1][page_token]
      dynamic_template = nil
      dynamic_template = page_data(page_token) if feature?(:layout_customization)
      handler = partial.include?('.html.erb') ? [:erb] : [:portal]
      _content = render_to_string template: partial.sub('.portal', '').sub('.html.erb', ''), handlers: handler, layout: false,
                :locals => { :dynamic_template => dynamic_template } if dynamic_template.nil? || !dynamic_template.blank?         
      @page_yield = @content_for_layout = _content
    end

    def page_data(page_token)
      page_type ||= Portal::Page::PAGE_TYPE_KEY_BY_TOKEN[:v1][page_token]
      @current_page = @portal_template.fetch_page_by_type( page_type )
      page_template = @current_page.content unless @current_page.blank?
      if preview?
        draft_page = @portal_template.page_from_cache(page_token)
        page_template = draft_page[:content] unless draft_page.nil?
      end
      page_template
    end
    # Need to move from if else to switch
    def current_tab token    
      if [:portal_home, :announcements_home, :announcement_view].include?(token)
        @current_tab ||= "home"
      elsif [:catalog_items, :catalog_item, :purchase_order].include? token
        @current_tab ||= "service_catalog"
      elsif [ :solution_home, :solution_category, :article_list, :article_view ].include?(token)
        @current_tab ||= "solutions"
      elsif [ :ticket_list, :ticket_view ].include?(token)
        @current_tab ||= "tickets"
      elsif [ :search ].include?(token)
        @current_tab ||= "search"
      elsif [ :employee_onboarding, :employee_onboarding_new, :employee_onboarding_view, :employee_onboarding_tkt_view ].include?(token)
        @current_tab ||= "employee_onboarding"
      elsif [ :offboarding, :offboarding_new, :offboarding_view, :onboarding_view ].include?(token)
        @current_tab ||= "employee_offboarding"
      elsif [ :change_list, :change_view].include?(token)
        @current_tab ||= "changes"
      end
    end

    def process_template_liquid
      Portal::Template::TEMPLATE_MAPPING_RAILS3.each do |t|
        dynamic_template = template_data(t[0]) if feature?(:layout_customization) && !current_account.support_v2_flag?
        _content = render_to_string(:partial => t[1], :layout => false, :handlers => [t[2]],
                    :locals => { :dynamic_template => dynamic_template }) if dynamic_template.nil? || !dynamic_template.blank?
        instance_variable_set :"@#{t[0]}", _content
      end
    end

    def template_data(sym)
      begin
        data = @portal_template[sym] 
        data = @portal_template.get_draft[sym] if preview? && @portal_template.get_draft
      rescue => e
        NewRelic::Agent.notice_error(e,{:description => "Error on head customization"})
        data = nil
      end
      data
    end

    def choose_layout
      SUPPORT_LAYOUT
    end

    protected

    def render_tracker
      File.open("#{Rails.root}/public/images/misc/spacer.gif", 'rb') do |f|
        send_data f.read, :type => "image/gif", :disposition => "inline"
      end
    end

  private

  def set_cache_buster
    response.headers['Cache-Control'] = 'no-store, max-age=0'
  end

  def agent?
    current_user && current_user.agent?
  end

  def page_meta_v2(items)
    PaginationBlueprint.support(collection: items)
  end
end
