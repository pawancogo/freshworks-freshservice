# encoding: utf-8
# Methods added to this helper will be available to all templates in the application.
module ApplicationHelper
  include AccountConstants
  include ActionView::Helpers::TextHelper
  include Gamification::GamificationUtil

  include AttachmentHelper
  include ConfirmDeleteHelper
  include RtlHelper
  include MemcacheKeys
  include Integrations::Util
  include Integrations::IntegrationHelper
  include DateTimeFormatter
  include Itil::Breadcrumbs
  include Itil::PlaceHoldersHelper
  include Asset::CiTypeToAssetType
  include AvatarHelper
  include TimeHelperMethods
  include AgentAvailabilityUtil
  include YirHelper
  include SubscriptionAdmin::SubscriptionHelper
  include CspHelper
  include Itil::Banner
  include FreshchatHelper
  include Admin::SaasManagementHelper
  include PathHelper
  include Itil::ConstructLookupField
  include Itil::RouteHelper
  include NewTagHelper
  include ::DewHelper
  include ::LnbHelper

  ASSETIMAGE = { help: "/assets/helpimages" }

  CRM_APPS = [:sugarcrm, :salesforce].freeze
  INCLUDE_BLANK = "...".freeze

  HTML_CONDITIONS = [
    ["lt IE 7", "ie6"],
    ["IE 7", "ie7"],
    ["IE 8", "ie8"],
    ["IE 9", "ie9"],
    ["IE 10", "ie10"],
    ["(gt IE 10)|!(IE)", "", true]
  ]

  SOLUTIONS_PATH = {
    all_articles: '/a/solutions/articles/filters/all_articles',
    kbase_insights: '/a/knowledge-insights'
  }

  SOLUTION_ARTICLE_NEW_EDIT_PATHS = [
    %r{/a/solutions/articles/new},
    %r{/a/solutions/articles/[0-9]+/edit}
  ].freeze

  REDACTOR_MOMENT_LOCALES = ['ar', 'ca', 'cs', 'da', 'de', 'en', 'es', 'et', 'fi', 'fr', 'hu', 'id', 'it', 
    'ja-jp','ko', 'nb-no', 'nl', 'pl', 'pt-br', 'pt-pt', 'ru-ru', 'sk', 'sl', 'sv-se', 'tr', 'zh-cn'].freeze

  NODE_ACTION_RULES = -> do
    {
      subflow: {
        pre_check: Account.current.er_subflows?,
        actions: {
          clone: {
            disabled: !Account.current.subflows_feature?
          }
        }
      },
      reader: {
        pre_check: Account.current.er_subflows?,
        actions: {
          clone: {
            disabled: !Account.current.business_object_feature?
          },
          submit: {
            disabled: !Account.current.business_object_enabled?
          }
        }
      },
      loop: {
        pre_check: Account.current.er_wf_loop_node?,
        actions: {
          edit: {
            disabled: !Account.current.loop_blocks_feature?
          }
        }
      },
    }.freeze
  end

  def open_html_tag(add_theme_class = false, additional_classes = '')
    language = I18n.locale.to_s
    date_format = DATEFORMATS[current_account.account_additional_settings_from_cache.date_format] rescue :non_us
    theme_class = add_theme_class ? root_theme_class : ''

    HTML_CONDITIONS.map { |h|
      %(
        <!--[if #{h[0]}]>#{h[2] ? '<!-->' : ''}<html class="no-js #{additional_classes} #{theme_class} #{h[1]}" lang="#{
          language }" dir="#{current_direction?}" data-date-format="#{date_format}">#{h[2] ? '<!--' : ''}<![endif]-->)
    }.join.html_safe
  end

  # TODO [CLEANUP_CLASSIC_UI]: Remove the fservice-* classes once Classic UI is sunset. Handle the theme based styling in CSS.
  def root_theme_class
    if current_user.present? && classic_ui_enabled?
      'fservice-' + current_user.theme_preference + '-theme'
    elsif current_user.present?
      'fservice-' + current_user.theme_preference + '-theme' + ' dew-' + current_user.theme_preference + '-theme'
    else
      ''
    end
  end

  def force_light_theme
    path_patterns = [
      %r{/a/[a-z]+/[0-9]+/print$}
    ]
    return (request && request.path) ? path_patterns.any? { |pattern| pattern.match?(request.path) } : false
  end

  def spacer_image_url
    asset_path('misc/spacer.gif')
  end

  def trial_expiry_title(trial_days)
    if trial_days == 0
      t('trial_one_more_day').html_safe
    elsif trial_days > 0
      t('trial_will_expire_in', :no_of_days => pluralize(trial_days, t('trial_day'), t('days')) ).html_safe
    else trial_days < 0
      t('trial_expired_on' ).html_safe
    end
  end

  def format_float_value(val)
    if !(val.is_a? Integer)
      sprintf( "%0.01f", val)
    else
      return val.to_s
    end
  end

  # TODO: Group together in a module. --- START
  def helpdesk_theme_url
    "/helpdesk/theme.css?v=#{Theme::HelpdeskController::THEME_VERSION}#{current_portal.updated_at.to_i}"
  end

  def current_account_theme_id
    current_account.holiday_theme? && current_account.main_portal_from_cache.theme_id
  end

  def support_theme_url
    "/support/#{stylesheet_name}?v=#{theme_version}"
  end

  def mobile_theme_url
    "/mobile/#{stylesheet_name}?v=#{theme_version}"
  end

  def support_v2_theme_url
    child_portal_url || "/support_v2/#{stylesheet_name}?v=#{support_v2_theme_version}"
  end

  def child_portal_url
    return unless child_portal_preview_set?
    "/support_v2/#{stylesheet_name}?v=#{support_v2_theme_version}&portal_id=#{current_portal.id}"
  end

  def child_portal_preview_set?
    respond_to?(:child_portal_preview?) && child_portal_preview?
  end

  def support_v2_theme_version
    Support::PortalCustomization.new(params: params, portal: current_portal).call.theme_version
  end

  def stylesheet_name
    is_current_language_rtl? ? 'theme_rtl.css' : 'theme.css'
  end

  def portal_theme_version
    current_account.support_v2_enabled? ? support_v2_theme_version : "#{Portal::APP_CACHE_VERSION}#{current_portal.template.updated_at.to_i}"
  end

  def theme_version
    preview? ? "#{Time.now.to_i}&preview=true" : portal_theme_version
  end
  # TODO: Group together in a module. --- END

  def logo_url(portal = current_portal)
    portal.logo_url_from_cache
  end

  def fav_icon_url(portal = current_portal)
    portal.favicon_url_from_cache
  end

  def ticket_status_hash
    Hash[Helpdesk::TicketStatus.status_names(current_account)]
  end

  def percentage(numerator, denominator)
    if denominator == 0
      "-"
    else
      format_float_value(100 * numerator / denominator) + '%'
    end
  end

  NO_FADE_NOTICE = 'no_fade_notice'
  NO_FADE_ERROR = 'no_fade_error'
  FLASH_NOTICE = 'notice'
  FLASH_SUCCESS = 'success'
  FLASH_ERROR = 'error'
  FLASH_TYPES = [FLASH_NOTICE, FLASH_ERROR, NO_FADE_NOTICE, NO_FADE_ERROR, 'warning', 'info'].freeze

  def show_flash
    flash_messages = []
    flash.each do |type, message|
      if FLASH_TYPES.include?(type)
        options = ", '', {timeOut:0, extendedTimeOut:0}".freeze if type.eql?(NO_FADE_NOTICE) || type.eql?(NO_FADE_ERROR)
        type = FLASH_SUCCESS if type.eql?(FLASH_NOTICE) || type.eql?(NO_FADE_NOTICE)
        type = FLASH_ERROR if type.eql?(NO_FADE_ERROR)
        message = message.to_s.gsub(/\n/, ' ').gsub(/'/, "\\\\'").html_safe
        text = "<script>toastr.#{type}('#{message}'#{options});</script>"
        flash_messages << text.html_safe if message.present?
      end
    end
      flash.discard
      flash_messages.join("\n".freeze).html_safe
  end

  def marketplace_flash
    mkp_flash = []
    {notice: "success", warning: "warning", error: "danger"}.each do |type, message|
      mkp_flash << {"type" => message, "message" => flash[type]} if flash[type]
    end
    mkp_flash
  end

  def show_admin_flash
    [:notice, :warning, :error].collect {|type|
      content_tag('div', "<a class='close' data-dismiss='alert'>×</a>#{flash[type]}".html_safe,
        id: type, class: "alert alert-block alert-#{type}") if flash[type]
    }.join.html_safe
  end

  # def show_announcements
  #   if privilege?(:helpdesk_actions)
  #     @current_announcements ||= SubscriptionAnnouncement.current_announcements(session[:announcement_hide_time])
  #     render :partial => "/shared/announcement", :object => @current_announcements unless @current_announcements.blank?
  #   end
  # end

  def truncate_content(content, content_length)
     truncate(content, :length => content_length)
  end

  def page_title
    portal_name = " : #{h(current_portal.portal_name.html_safe)}" if current_portal.portal_name.present?
    "#{(@page_title || t('helpdesk_title'))}#{portal_name}"
  end

  def page_description
    @page_description
  end

  def page_keywords
    @page_keywords
  end

  def page_canonical
    @page_canonical
  end

  def preview_portal(relative_path, category = nil)
    path = relative_path
    unless (category.nil? || category.portal_ids.empty? || category.portal_ids.include?(current_portal.id))
      path = ["#{category.portals.last.url_protocol}://", category.portals.last.host, relative_path].join
    end

    %(<span class="tooltip pull-right portal-preview-icon" title="#{t('solution.view_on_portal')}">
      #{link_to('<i class="ficon-open-in-new-window fsize-21"></i>'.html_safe, path, :target => "_blank")}
    </span>).html_safe
  end

  def tab(title, url, cls = false, tab_name="")
    options = (current_user && current_user.agent?) ? {"data-pjax" => "#body-container", "data-keybinding" => shortcut("app_nav.#{strip_tags(title).downcase.html_safe}"), "title" => title} : {}
    if tab_name.eql?(:tickets)
      options.merge!({:"data-parallel-url" => "/helpdesk/tickets/filter_options", :"data-parallel-placeholder" => "#ticket-leftFilter"})
    end
    content_tag('li', link_to(strip_tags(title).html_safe, url, options), :class => ( cls ? "active": "" ), :"data-tab-name" => tab_name )
  end

  def show_ajax_flash(page)
    flash_messages = []
    flash.each do |type, message|
     if FLASH_TYPES.include?(type)
        options = ", '', {timeOut:0, extendedTimeOut:0}".freeze if type.eql?(NO_FADE_NOTICE) || type.eql?(NO_FADE_ERROR)
        type = FLASH_SUCCESS if type.eql?(FLASH_NOTICE) || type.eql?(NO_FADE_NOTICE)
        type = FLASH_ERROR if type.eql?(NO_FADE_ERROR)
        message = message.to_s.gsub(/\n/, ' ').html_safe
        text = "<script>toastr.#{type}('#{message}'#{options});</script>"
        flash_messages << text.html_safe if message
     end
    end
    flash.discard
    flash_messages.join("\n".freeze).html_safe
    page.replace_html :noticeajax, flash_messages
  end

  def pjax_link_to(title, url, options = {}, ember_route = nil, react_route = nil, vue_route = nil)
    if(ember_route)
      options[:"data-ember-transition"] = ember_route.to_json
      options[:"data-pjax"] = "#ember-body-content"
    elsif(react_route)
      options[:"data-modern-transition"] = react_route.to_json
      options[:"data-pjax"] = "#react-body-content"
    elsif(vue_route)
      options[:"data-modern-transition"] = vue_route.to_json
      options[:"data-pjax"] = "#vue-body-content"
    else
      options[:"data-pjax"] = "#body-container"
    end

    link_to(title, url, options)
  end

  def each_or_message(partial, collection, message, locals = {})
    render(:partial => partial, :collection => collection, :locals => locals) || content_tag(:div, message.html_safe, :class => "list-noinfo")
  end

  def each_or_new(partial_item, collection, partial_form, partial_form_locals = {})
    render(:partial => partial_item, :collection => collection) || render(:partial => partial_form, :locals => partial_form_locals)
  end

  # A helper to show an enable disalbed toggle button like iphone
  # The toggle_url can be a controller action that will toggle based on the status
  def on_off_button(obj, toggle_url, text_on = t("enabled"), text_off = t("disabled"), tip_on = t("tip_on"), tip_off = t("tip_off"))
    button_text = (obj) ? text_on : text_off
    button_title = (obj) ? tip_off : tip_on
    button_class = (obj) ? "iphone-active" : "iphone-inactive"
    link_to "<strong> #{ button_text } </strong><span></span>".html_safe, toggle_url, { :class =>
      "uiButton special #{button_class} custom-tip-top", :title => button_title, :method => 'put' }
  end

  def render_association_detach_links(path, link_class, modal_title, data_target)
    link_to "", path, 
                :class => link_class,
                :title => modal_title,
                "data-target" => data_target, 
                "data-submit-loading" => I18n.t("portalcss.please_wait"),
                "data-submit-label" => I18n.t("itil.detach"),
                "data-close-label" => I18n.t("itil.close"),
                :rel => "freshdialog" 
  end

  def can_show_association_btn?
    (@item.is_a?(Helpdesk::Ticket) && privilege?(:edit_ticket_properties, @item) && show_ticket_association_btn) || (@item.is_a?(Itil::Change) && edit_privilege?(@item)) || (@item.is_a?(Itil::Problem) && edit_privilege?(@item)) || (@item.is_a?(Itil::Release) && edit_privilege?(@item) && privilege?(:view_changes))
  end

  # is_freshrelease_enabled method is used in places such as associations, calender, task dashboard etc where we need freshrelease entities to be shown in BOTH V2 AND V3(New gen. PM).
  # if we need to restrict freshrelease items to only v3 we can include checks SPECIFICALLY IN THOSE PLACES instead of using this method.
  def is_freshrelease_enabled
    # to maintain the behavior of this method in freshrelease v2 and in new gen pm, we return nil in case the conditions fail and return the installed app data if the conditions pass
    return nil if current_user.fr_pm_access.eql?('none')
    return current_account.fr_app
  end

  def fr_domain
    data = is_freshrelease_enabled
    data.present? ? "https://#{data[:configs][:inputs][:domain]}/" : ""
  end

  # for v3 bundled customers, don't show freshrelease term
  def fr_translate(key)
    label = I18n.t(key)
    if current_account.fr_pm_enabled?
      # fall back check....without default param: we will get "translation missing: key_v3" error
      label = I18n.t("#{key}_v3", default: label)
    end
    label
  end

  def fr_entity_base_url
    base_url = fr_domain + "ws/"
    base_url = Ember::Constants::PM_ENTITY_BASE_URL if current_account.fr_pm_enabled?
    base_url
  end

  # associated_freshrelease_item_count makes use of the fact that project keys will only have alphanumeric chanracters and issue keys will compulsorily have the '-' character.
  # As we move forward towards future stages of fs-fr integration, this data could obtained via freshrelease api instead of storing it in freshservice database.
  def associated_freshrelease_item_count(item_id, item_type, type = "all")
    associated_items = current_account.installed_app_data("freshrelease").integrated_resources.where(local_integratable_id: item_id, local_integratable_type: item_type)
    count = 0;
    case type
    when "all"
      count = associated_items.size
    when "issue"
      count = associated_items.where("remote_integratable_id LIKE ?", "%-%").size
    when "project"
      count = associated_items.where("remote_integratable_id NOT LIKE ?", "%-%").size
    end
    return count
  end

  def associated_purchase_orders_count(item_id)
    Helpdesk::Ticket.find_by(id: item_id).purchase_orders.size
  end

  def get_ticket_association_count
    association_count = 0
    if current_account.features_included?(:itil_modules)
      association_count += incident_associations_count
    end
    if current_account.features_included?(:project)
      itil_ticket = current_account.itil_tickets.select("project_id").find_by(ticket_id: @item.id)
      association_count += itil_ticket.attributes.select { |_k, v| v.present? }.size
    end
    association_count += associated_freshrelease_item_count(@item.display_id, @item.class.name) if is_freshrelease_enabled
    association_count += associated_purchase_orders_count(@item.id) if current_account.features_included?(:purchase_order)
    return association_count
  end

  def incident_associations_count
    Account.current.itil_module_mappings.where(primary_item_id: @item.id, primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket]).count
  end

  def get_change_association_count
    association_count = 0
    association_count += change_associated_tickets.size
    association_count += change_associated_tickets_caused.size
    association_count += change_associated_problems.size
    if current_account.ticket_archival?
      association_count += @item.archived_tickets.exclude_archived_ws.size
      association_count += @item.archived_tickets_caused.exclude_archived_ws.size
    end
    association_count += 1 if @item.release&.from_non_archived_ws.present?
    association_count += 1 if current_account.features_included?(:project) && @item.project_id
    association_count += associated_freshrelease_item_count(@item.display_id, @item.class.name) if is_freshrelease_enabled
    return association_count
  end

  def get_problem_association_count
    association_count = 0
    association_count += problem_associated_tickets.size
    association_count += @item.archived_tickets.exclude_archived_ws.size if current_account.ticket_archival?
    association_count += Array(problem_associated_changes).size
    association_count += associated_freshrelease_item_count(@item.display_id, @item.class.name) if is_freshrelease_enabled
    return association_count
  end

  def show_ticket_association_btn
    po_module_check = current_account.features_included?(:purchase_order) && @item.service_request? && current_user.privilege?(:create_and_edit_purchase_orders)
    itil_module_check = current_account.features_included?(:itil_modules) && ((!@item.service_request? && (privilege?(:create_problems) || privilege?(:manage_problems) || privilege?(:view_problems))) || (privilege?(:create_changes) || privilege?(:manage_changes) || privilege?(:view_changes)))
    project_module_check = (current_account.features_included?(:project) && !@item.service_request? && (current_user.privilege?(:manage_all_projects) || current_user.privilege?(:manage_own_projects)))
    fr_project_module_check = (is_freshrelease_enabled && current_user.privilege?(:work_on_projects))
    po_module_check || itil_module_check || project_module_check || fr_project_module_check
  end

  def rfc_allowed_account?
    current_account.features_included?(:itil_modules) && (current_account.rfc_lower_plan? || SubscriptionPlan::RFC_ALLOWED_PLANS.key?(current_account.subscription.plan_id))
  end

  def get_img(file_name, type)
    image_tag("#{ASSETIMAGE[type]}/#{file_name}", :class => "#{type}_image")
  end

  def render_item(value, type = "text")
    unless value.blank?
      case type
        when "text" then
          content_tag :div, value
        when "link" then
          auto_link(value).html_safe
      end
    end
  end

  def fd_menu_link(text, url, is_active)
    text << "<span class='icon ticksymbol'></span>" if is_active
    class_name = is_active ? "active" : ""
    link_to(text.html_safe, url, {class: class_name, tabindex: "-1"})
  end

  def btn_dropdown_menu(btn, list, options = {})
    output = ""
    output << %(<div class="btn-group dropdown">)
    output << link_to(btn[0], btn[1], options.merge({class: "btn btn-primary", "tabindex" => "-1"}))
        output << %(<button class="btn btn-primary dropdown-toggle" data-toggle="dropdown" href="#">
                  <i class="caret"></i>
                </button>)
    output << dropdown_menu(list, options)
    output << %(</div>)

    output.html_safe
  end

  def dropdown_menu(list, options = {})
    return if list.blank?
    output = ""
    output << %(<ul class="dropdown-menu #{options['ul_class']}" role="menu" aria-labelledby="dropdownMenu">)

    list.each do |item|
      unless item.blank?
        if item[0] == :divider
          output << %(<li class="divider"></li>)
        elsif item[0] == :header
          output << %(<div class="dropdown-header">#{item[1]}</div>)
        else
          li_opts = (item[3].present?) ? options.merge(item[3]) : options
          li_opts.merge!("tabindex" => "-1")
          output << %(<li class="#{item[2] ? "active" : ""}">#{ link_to item[0], item[1], li_opts}</li>)
        end
      end
    end
    output << %(</ul>)
    output.html_safe
  end

  def placeholder_list(fields)
    ph_button_list = ""
    fields.each do |field|
      next if field.blank?
              ph_button_list << content_tag(:li,
                                            content_tag(:div,
                                                        (content_tag(:button,
                                                                     field[1],
                                                                     class: 'btn btn-mini',
                                                                     "data-placeholder": field[0],
                                                                     title: field[2]) + nested_ph_menu(field[4])).html_safe,
                                                        class: 'btn-group').html_safe,
                                            class: 'ph-item', id: "placeholder-btn-#{field[3]}")
    end

    add_show_more_less_buttons(ph_button_list)
    content_tag(:ul, ph_button_list.html_safe, class: 'ph-list').html_safe
  end

  def add_show_more_less_buttons(ph_button_list)
    [:more, :less].each do |toggle_val|
      ph_button_list << content_tag(:li,
                                    content_tag(:button, "",
                                                class: "btn btn-mini ficon-ellipsis ph-#{toggle_val}",
                                                title: "Show #{toggle_val.capitalize}").html_safe,
                                    class: 'ph-more-less')
    end
  end

  def nested_ph_menu nested_data
    return "" unless nested_data.try(:[], :nested).present?

    nested_menu = ""
    nested_data[:nested].each do |nested|
      nested_menu << content_tag(:li,
                        link_to(nested[1], '#', :class => 'ph-btn tooltip', :"data-placeholder" => nested[0]),
                        :id => "placeholder-btn-#{nested[3]}")
    end
    (link_to(content_tag(:span, "", :class => 'caret'), '#', :class => 'btn btn-mini dropdown-toggle', :"data-toggle" => 'dropdown') +
    content_tag(:ul, nested_menu.html_safe, :class => 'dropdown-menu btn-block')).html_safe
  end

  def bottom_apps
    @bottomapps ||= {
      freshchat: current_account.freshchat_linked?,
      freshcaller: current_account.freshcaller_agent_enabled?,
      cti: current_user.agent? && current_account.installed_app_data(:cti).present?,
      explore_support_portal: current_account.primary_trial_account?
    }

    @bottomapps
  end

  def navigation_tabs
    navigation = ''
    agent_tabs.each do |_t|
      next if _t.length == 0
      if _t.length == 6
        if _t[5] # nested menu
          navigation << sub_tab(_t[0], _t[1], _t[2], _t[3]).html_safe
        else
          _t[0].each do |tab|
            active = (params[:controller] == _t[0]) || (_t[1] == @selected_tab || "/#{params[:controller]}" == _t[0])
            navigation << itil_tab(t("header.tabs.#{tab[1].to_s}"), tab[0], active && :active, tab[1] , tab[3]).html_safe if tab[2]
          end
        end
      else
        next unless _t[2]
        active = (params[:controller] == _t[0]) || (_t[1] == @selected_tab || "/#{params[:controller]}" == _t[0]) #selected_tab hack by Shan !history_active &&
        navigation << itil_tab(t("header.tabs.#{_t[1].to_s}"), _t[0], active && :active, _t[1], _t[3]).html_safe
      end
    end
    navigation.html_safe
  end

  def html_list(type, elements, options = {}, activeitem = 0)
    if elements.empty?
      ""
    else
      lis = elements.map { |x|
        content_tag("li", x.to_s.html_safe, :class => ("active first" if (elements[activeitem] == x)))
      }.join.html_safe
      content_tag(type, lis, options)
    end
  end

  def ul(*args)
    html_list("ul", *args)
  end

  def ol(*args)
    html_list("ol", *args)
  end

  def check_box_link(text, checked, check_url, check_method, uncheck_url, uncheck_method = :post)
    form_tag("", :method => :put) +
    check_box_tag("", 1, checked, :onclick => %{this.form.action = this.checked ? '#{check_url}' : '#{uncheck_url}';
      Element.down(this.form, "input[name=_method]").value = this.checked ? '#{check_method}' : '#{uncheck_method}';
      this.form.submit();    }) +
    content_tag("label", text, :class=>"reminder #{ checked ? "checked" : "unchecked" }")

  end

  def email_quoted?(text)
    text =~ /[^\n\r]+:\s*>/m
  end

  def email_before_quoted(text)
    text.split(/[^\n\r]+:\s*>/m)[0]
  end

  def email_after_quoted(text)
    before = email_before_quoted(text)
    text[before.size, text.size - before.size]
  end

  #Copied from SAAS kit
  def flash_notices
    [:notice, :error].collect {|type| content_tag('div', flash[type], :id => type) if flash[type] }
  end

  # Render a submit button and cancel link
  def submit_or_cancel(cancel_url = session[:return_to] ? session[:return_to] : url_for(:action => 'index'), label = 'Save Changes')
    content_tag(:div, submit_tag(label) + ' or ' +
      link_to('Cancel', cancel_url), :id => 'submit_or_cancel', :class => 'submit')
  end

  def discount_label(discount)
    (discount.percent? ? number_to_percentage(discount.amount * 100, :precision => 0) : number_to_currency(discount.amount)) + ' off'
  end
  #Copy ends here

  #Liquid template parsing methods used in Dashboard and Tickets view page
  def eval_activity_data(data)
    unless data['eval_args'].nil?
      data['eval_args'].each_pair do |k, v|
        data[k] = send(v[0].to_sym, v[1])
      end
    end
    data
  end

  def format_date_for_activity(time_in_seconds)
    formated_date(Time.zone.at(time_in_seconds), {:include_year => true})
  end

  def formatted_dueby_for_activity(time_in_seconds)
    "#{formated_date(Time.zone.at(time_in_seconds))}".tap do |f_t| f_t.gsub!(' at', ',') end
  end

  def formatted_date_for_activity_without_time(time_in_seconds)
    formated_date(Time.zone.at(time_in_seconds), {:include_year => true, :format => :short_day})
  end

  def responder_path(args_hash)
    request.format == "application/json" ? args_hash['name'] : link_to(h(args_hash['name']), user_path(args_hash['id']))
  end

  def comment_path(args_hash, link_display = t('activities.note'), options={ :'data-pjax' => false })
    link_to(link_display, "#{ticket_url args_hash['ticket_id']}#note#{args_hash['comment_id']}", options)
  end

  def email_response_path(args_hash)
    comment_path(args_hash, t('activities.email_response'))
  end

  def reply_path(args_hash)
    comment_path(args_hash, t('activities.reply'))
  end

  def fwd_path(args_hash)
    comment_path(args_hash, t('activities.forwarded'))
  end

  def merge_ticket_path(args_hash)
    request.format == "application/json" ? args_hash['subject']+"(##{args_hash['ticket_id']})" :
                                          link_to(args_hash['subject']+"(##{args_hash['ticket_id']})", "#{helpdesk_ticket_path args_hash['ticket_id']}}")
  end

  def split_ticket_path(args_hash)
    request.format == "application/json" ? args_hash['subject']+"(##{args_hash['ticket_id']})" :
                                           link_to(args_hash['subject']+"(##{args_hash['ticket_id']})", "#{helpdesk_ticket_path args_hash['ticket_id']}}")
  end

   def timesheet_path(args_hash, link_display = t('activities.time_entry'))
    link_display
  end
  # Liquid ends here..

  def requester_placeholders(association_name, basic_info = false, additional_info = false)
    placeholders = []

    requester_name = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('requester_name_key')
    if basic_info
      placeholders << ["{{#{association_name}.#{requester_name}.name}}", CustomTranslate.by_strategy('contact_name'), '', "#{association_name}_requester_name", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.#{requester_name}.firstname}}", CustomTranslate.by_strategy('requester_first_name'), '', "#{association_name}_requester_firstname", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.#{requester_name}.lastname}}", CustomTranslate.by_strategy('requester_last_name'), '', "#{association_name}_requester_lastname", { field_type: 'text' }]
      if association_name == 'ticket'
        placeholders << ["{{#{association_name}.from_email}}", CustomTranslate.by_strategy("custom_reports.ticket.field.req_email"), "", "#{association_name}_requester_email", { field_type: 'text' }]
      else
        placeholders << ["{{#{association_name}.#{requester_name}.email}}", CustomTranslate.by_strategy("custom_reports.ticket.field.req_email"), "", "#{association_name}_requester_email", { field_type: 'text' }]
      end
      placeholders << ["{{#{association_name}.#{requester_name}.phone}}", CustomTranslate.by_strategy('requester_phone_no'), "", "#{association_name}_requester_phone", { field_type: 'text' }]
    end

    if additional_info
      placeholders << ["{{#{association_name}.#{requester_name}.address}}", CustomTranslate.by_strategy('requester_address'),   "", "#{association_name}_requester_address", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.#{requester_name}.location_name}}", CustomTranslate.by_strategy('itil.email_notifications.placeholders.requester_location_name'),   "", "#{association_name}_requester_location_name", { field_type: 'text' }]
    end
    placeholders
  end

  def requested_for_placeholders(association_name, basic_info = false, additional_info = false)
    placeholders = []

    if basic_info
      placeholders << ["{{#{association_name}.name}}", I18n.t('requested_for_name'), '', "#{association_name}_name", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.firstname}}", I18n.t('requested_for_first_name'), '', "#{association_name}_firstname", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.lastname}}", I18n.t('requested_for_last_name'), '', "#{association_name}_lastname", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.email}}", I18n.t('custom_reports.ticket.field.req_for_email'), '', "#{association_name}_email", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.phone}}", I18n.t('requested_for_phone_no'), '', "#{association_name}_phone", { field_type: 'text' }]
    end

    if additional_info
      placeholders << ["{{#{association_name}.address}}", I18n.t('requested_for_address'),   '', "#{association_name}_address", { field_type: 'text' }]
      placeholders << ["{{#{association_name}.location_name}}", I18n.t('itil.email_notifications.placeholders.requested_for_location_name'),   '', "#{association_name}_location_name", { field_type: 'text' }]
    end
    placeholders
  end

  def requester_user_field_group_info(association_name, basic_information_group, additional_information_group)
    {
      basic_information_group.id.to_s => {
        name: basic_information_group.name,
        label: basic_information_group.label,
        visibility: basic_information_group.visibility,
        placeholders: requester_placeholders(association_name, true, false)
      },
      additional_information_group.id.to_s => {
        name: additional_information_group.name,
        label: additional_information_group.label,
        visibility: additional_information_group.visibility,
        placeholders: requester_placeholders(association_name, false, true)
      }
    }
  end

  def requested_for_user_field_group_info(association_name, basic_information_group, additional_information_group)
    {
      basic_information_group.id.to_s => {
        name: basic_information_group.name,
        label: basic_information_group.label,
        visibility: basic_information_group.visibility,
        placeholders: requested_for_placeholders(association_name, true, false)
      },
      additional_information_group.id.to_s => {
        name: additional_information_group.name,
        label: additional_information_group.label,
        visibility: additional_information_group.visibility,
        placeholders: requested_for_placeholders(association_name, false, true)
      }
    }
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
  #Ticket place-holders, which will be used in email and comment contents.
   def ticket_placeholders(workflow_module = false, hr_data_management_supported = false, restricted_placeholder_supportable_module = false, is_canned_response_module: false) # To do.. i18n
    default_fields_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
    if hr_data_management_supported
      basic_information_group = Account.current.user_basic_info_field_group
      additional_information_group = Account.current.user_additional_info_field_group
    end
    requester_key = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('requester_name_key')
    place_holders = {
      tickets: [
        ['{{ticket.id}}', I18n.t("custom_reports.ticket.field.display_id"), '', 'ticket_id', { field_type: 'text' }],
        ['{{ticket.subject}}', I18n.t("custom_reports.ticket.field.subject"), '', 'ticket_subject', { field_type: 'text' }],
        ['{{ticket.description}}', I18n.t("custom_reports.ticket.field.description"), '', 'ticket_description', { field_type: 'paragraph' }],
        ['{{ticket.url}}', I18n.t('dispatch.ticket_url'), I18n.t('dispatch.ticket_url_note'), 'ticket_url', { field_type: 'text' }],
        *(url_contact_view_placeholder if is_canned_response_module),
        ['{{ticket.public_url}}', I18n.t('dispatch.ticket_public_url'), I18n.t('dispatch.ticket_public_url_note'), 'ticket_public_url', { field_type: 'text' }],
        *(public_url_contact_view_placeholder if is_canned_response_module),
        *add_portal_url('ticket'),
        add_due_by_time_placeholder(workflow_module),
        ['{{ticket.tags}}', I18n.t('dispatch.tags'), '', 'ticket_tags', { field_type: 'text' }],
        ['{{ticket.latest_public_comment}}', I18n.t('dispatch.last_public_comment'), '', 'ticket_latest_public_comment', { field_type: 'paragraph' }],
        ['{{ticket.group.name}}', CustomTranslate.by_strategy('dispatch.group_name'), '', 'ticket_group_name', { field_type: 'text' }],
        ['{{ticket.agent.name}}', I18n.t('dispatch.agent_name'), '', 'ticket_agent_name', { field_type: 'text' }],
        ['{{ticket.agent.email}}', I18n.t('dispatch.agent_email'), "", 'ticket_agent_email', { field_type: 'text' }],
        ['{{ticket.department}}', msp_content_change('dispatch.ticket_department'), '', 'ticket_department_name', { field_type: 'text' }],
        add_workspace_placeholder('ticket'),
        *add_approval_placeholders('ticket', workflow_module)
      ],
      ticket_fields: [
        ['{{ticket.status}}', default_fields_custom_label[:status] , '', 'ticket_status', { field_type: 'text' }],
        ['{{ticket.priority}}', default_fields_custom_label[:priority] , '', 'ticket_priority', { field_type: 'text' }],
        ['{{ticket.source}}', default_fields_custom_label[:source] , I18n.t('dispatch.ticket_source_note'), 'ticket_source', { field_type: 'text' }],
        ['{{ticket.ticket_type}}', I18n.t("custom_reports.ticket.field.ticket_type"), '', 'ticket_type', { field_type: 'text' }]
      ],
      "#{requester_key}":
      if hr_data_management_supported
        requester_user_field_group_info('ticket', basic_information_group, additional_information_group)
      else
        requester_placeholders('ticket', true, true)
      end,
      **add_requested_for_placeholders(hr_data_management_supported, basic_information_group, additional_information_group),
      helpdesk: [
        ['{{service_desk_name}}', I18n.t('dispatch.helpdesk_name'), '', 'helpdesk_name', { field_type: 'text' }],
        *(client_service_desk_name_placeholder if is_canned_response_module)
      ]
    }
    add_client_placeholders('ticket', place_holders)
    # sandbox check can be removed once AMS is supported in sandbox
    primary_alert_placeholders(place_holders) if !Account.current.is_sandbox? && Account.current.alert_management_enabled? && workflow_module && module_type.eql?(:ticket)
    place_holders[:tickets].push(['{{ticket.default_resolution_notes}}', I18n.t('dispatch.ticket_resolution_notes'), "", 'ticket_resolution_notes', { field_type: 'paragraph' }])
    if Account.current.workload_management_enabled? && workflow_module
  		planned_nested_vals = [[['{{ticket.planned_start_date_iso}}', "#{I18n.t('ticket.planned_start_date')} ISO", '', 'planned_start_date_iso', { field_type: 'text' }]], [['{{ticket.planned_end_date_iso}}', "#{I18n.t('ticket.planned_end_date')} ISO", '', 'planned_end_date_iso', { field_type: 'text' }]]]
  		place_holders[:ticket_fields].push(['{{ticket.planned_start_date}}', I18n.t('ticket.planned_start_date'), get_date_field_placeholder, 'ticket_planned_start_date', { nested: planned_nested_vals[0], field_type: 'text' }])
  		place_holders[:ticket_fields].push(['{{ticket.planned_end_date}}', I18n.t('ticket.planned_end_date'), get_date_field_placeholder, 'ticket_planned_end_date', { nested: planned_nested_vals[1], field_type: 'text' }])
      place_holders[:ticket_fields].push(['{{ticket.planned_effort}}', I18n.t('ticket_fields.fields.planned_effort'), '', 'ticket_planned_effort', { field_type: 'number' }])
    end
    ticket_fields_misc_placeholders(place_holders, default_fields_custom_label, workflow_module)
    place_holders[:tickets].reject!(&:blank?)
    place_holders[:tickets] << ['{{ticket.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'ticket_task_dependency_status', { field_type: 'text' }]

    add_account_url_placeholder(place_holders) if workflow_module
    add_requester_placeholders(place_holders, :ticket, true) if !Account.current.old_sandbox? && restricted_placeholder_supportable_module
    place_holders
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

  def add_requested_for_placeholders(hr_data_management_supported, basic_information_group, additional_information_group)
    return {} unless WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('add_requested_for_placeholders?')
    return {} if email_notifications_obj&.token&.eql?(:pir_approval)

    { requested_for:
      if hr_data_management_supported
        requested_for_user_field_group_info('ticket.actual_requester', basic_information_group, additional_information_group)
      else
        requested_for_placeholders('ticket.actual_requester', true, true)
      end
    }
  end

  def primary_alert_placeholders(place_holders)
      place_holders[:alert] = [
          ['{{ticket.primary_alert.resource}}', I18n.t('ticket.alert_fields.resource'), '', 'resource', { field_type: 'text' }],
          ['{{ticket.primary_alert.metric_name}}', I18n.t('ticket.alert_fields.metric_name'), '', 'metric_name', { field_type: 'text' }],
          ['{{ticket.primary_alert.metric_value}}', I18n.t('ticket.alert_fields.metric_value'), '', 'metric_value', { field_type: 'text' }],
          ['{{ticket.primary_alert.subject}}', I18n.t('ticket.alert_fields.subject'), '', 'subject', { field_type: 'text' }],
          ['{{ticket.primary_alert.status}}', I18n.t('ticket.alert_fields.state'), '', 'status', { field_type: 'text' }],
          ['{{ticket.primary_alert.severity}}', I18n.t('ticket.alert_fields.severity'), '', 'severity', { field_type: 'text' }],
          ['{{ticket.primary_alert.additional_info}}', I18n.t('ticket.alert_fields.additional_info'), '', 'additional_info', { field_type: 'text' }],
          ['{{ticket.primary_alert.integration_name}}', I18n.t('ticket.alert_fields.integration_name'), '', 'integration_name', { field_type: 'text' }],
          ['{{ticket.primary_alert.node}}', I18n.t('ticket.alert_fields.node'), '', 'node', { field_type: 'text' }],
          ['{{ticket.primary_alert.description}}', I18n.t('ticket.alert_fields.description'), '', 'description', { field_type: 'paragraph' }],
          ['{{ticket.primary_alert.id}}', I18n.t('ticket.alert_fields.id'), '', 'id', { field_type: 'text' }],
          ['{{ticket.primary_alert.created_at}}', I18n.t('ticket.alert_fields.created_at'), get_date_field_placeholder, 'created_at', { field_type: 'text' }],
          ['{{ticket.primary_alert.occurrence_time}}', I18n.t('ticket.alert_fields.occurrence_time'), get_date_field_placeholder, 'occurrence_time', { field_type: 'text' }],
          ['{{ticket.primary_alert.tags}}', I18n.t('ticket.alert_fields.tags'), '', 'tags', { field_type: 'text' }],
          ['{{ticket.primary_alert.acknowledged_by.name}}', I18n.t('ticket.alert_fields.acknowledged_by'), '', 'acknowledged_by_name', { field_type: 'text' }]
        ]
  end

  def ticket_fields_misc_placeholders(place_holders, default_fields_custom_label, wf_exp_feature)
    # Custom Field Placeholders
    ticket_custom_fields_placeholders('ticket', place_holders[:ticket_fields], wf_exp_feature)

    # Custom content fields
    ticket_content_field_placeholders('ticket', place_holders[:ticket_fields])

    # Survey Placeholders
    if current_account.features_included?(:surveys) && email_notifications_obj && !email_notifications_obj.token.eql?(:requested_item_stage_change)
      place_holders[:tickets] << ['{{ticket.satisfaction_survey}}', 'Satisfaction survey',
        'Includes satisfaction survey.', 'ticket_satisfaction_survey', { field_type: 'text' } ]
    end

    if Integrations::SurveyMonkey.placeholder_allowed?(current_account)
      place_holders[:tickets] << [ '{{ticket.surveymonkey_survey}}', 'Surveymonkey survey',
        'Includes text/link to survey in Surveymonkey', 'ticket_suverymonkey_survey', { field_type: 'text' } ]
    end

    if current_account.urgency_impact_present?
      place_holders[:ticket_fields].concat([
        ['{{ticket.urgency}}', default_fields_custom_label[:urgency], '', 'ticket_urgency', { field_type: 'text' }],
        ['{{ticket.impact}}', default_fields_custom_label[:impact], '', 'ticket_impact', { field_type: 'text' }]
      ])
    end
    if current_account.features_included?(:service_catalog) && !(email_notifications_obj&.token&.eql?(:pir_approval))
      request_key = :service_item
      # wf_exp_feature value will be true only for workflow module.
      if wf_exp_feature && Account.current.itsm_wf_sf_placeholders?
        place_holders[request_key] = sr_field_placeholders_with_shared_fields
      else
        place_holders[request_key] = sr_field_placeholders
      end
    end
    if current_account.journeys_enabled? && wf_exp_feature
      request_key = :employee_journeys
      place_holders[request_key] = [
        ['{{ticket.journey_request.id}}', "#{I18n.t('dispatch.journey_request_id')}" , '', 'journey_request_id']
      ]
    end
    return unless current_account.features_included?(:default_category)
    place_holders[:ticket_fields] << construct_category_field_placeholders(:ticket)
  end

  def sr_field_placeholders
    [
      ['{{ticket.service_requested_for}}', "#{I18n.t('catalog.service_request.form.requested_for')}" , '', 'ticket_service_requested_for', { field_type: 'text' }],
      ['{{ticket.service_request_cost}}', "#{I18n.t('cmdb.contract.total_cost')}" , "#{I18n.t('dispatch.service_request_cost')}", 'ticket_service_request_cost', { field_type: 'text' }],
      ['{{ticket.service_request_item_names}}', "#{I18n.t('itil.ticket.approvals.requested_items')}" , '', 'ticket_service_request_item_names', { field_type: 'text' }],
      ['{{ticket.service_item_fields}}', "#{I18n.t('dispatch.service_item_fields')}" , "#{I18n.t('dispatch.service_item_fields_info')}", 'ticket_service_item_fields', { field_type: 'text' }],
      ['{{ticket.visible_service_item_fields}}', "#{I18n.t('dispatch.visible_service_item_fields')}" , "#{I18n.t('dispatch.visible_service_item_fields_info')}", 'ticket_visible_service_item_fields', { field_type: 'text' }]
    ]
  end
  module_function :sr_field_placeholders

  def sr_field_placeholders_with_shared_fields(association_name = 'ticket')
    default_placeholders = sr_field_placeholders
    shared_field_placeholders = sr_shared_field_placeholders(association_name)

    result = {
      default: {
        name: I18n.t('admin.workflow.placeholders.default_fields'),
        label: I18n.t('admin.workflow.placeholders.default_fields'),
        placeholders: default_placeholders,
        visibility: 1
      }
    }

    if shared_field_placeholders.present?
      result[:shared_field] = {
        name: I18n.t('admin.workflow.placeholders.shared_fields'),
        label: I18n.t('admin.workflow.placeholders.shared_fields'),
        placeholders: shared_field_placeholders,
        visibility: 1,
        tooltip_info: I18n.t('admin.workflow.placeholders.shared_fields_tooltip')
      }
    end
    result
  end

  def group_avatar
    content_tag( :div, image_tag("/assets/fillers/group-icon.png",{:onerror => "imgerror(this)",:size_type => :thumb} ), :class => "image-lazy-load", :size_type => :thumb )
  end
  # Avatar helper for user profile image
  # :medium and :small size of the original image will be saved as an attachment to the user
  def user_avatar(user, profile_size = :thumb, profile_class = "preview_pic", options = {})
    #Hack. prod issue. ticket: 55851. Until we find root cause. It was not rendering view at all.
    #Remove once found the cause.
    user = User.new if user.nil?
    img_tag_options = { "onerror" => "imgerror(this)", "alt" => user.name, "size_type" => profile_size, "role" => "presentation" }
    if options.include?(:width)
      img_tag_options[:width] = options.fetch(:width)
      img_tag_options[:height] = options.fetch(:height)
      img_tag_options[:alt] = user.name
    end

    if current_account.freshid_org_v2_enabled? || user.avatar
      img_tag_options[:"data-src"] = user.avatar_url_with_expiry(profile_size, nil, 7.days.to_i)
      img_tag_options[:class] = profile_size
      img_tag_options[:alt] = user.name
      img_src_url = (current_account.freshid_org_v2_enabled? && img_tag_options[:"data-src"].present?) ? img_tag_options[:"data-src"] : "#{asset_host_url}/assets/misc/profile_blank_#{profile_size}.gif"
      ActionController::Base.helpers.content_tag(:div, ActionController::Base.helpers.image_tag(img_src_url, img_tag_options), :class => "#{profile_class} image-lazy-load", :size_type => profile_size )
    else
      avatar_generator(user.name || "", profile_size, profile_class, options)
    end
  end

  def isalpha(str)
    str.match(/[^!@#,\$%\^\&\*\(\)\+_\-\?\<\>:"';\.\d ]$/)
  end

  def avatar_generator( username, profile_size = :thumb, profile_class = "preview_pic", opt = {} )
    img_tag_options = { :onerror => "imgerror(this)", :alt => t('user.profile_picture'), :class => [profile_size, profile_class] }
    username = username.lstrip
    if username.present? && isalpha(username[0]).present?
       ActionController::Base.helpers.content_tag( :div, username[0], role: "presentation", 'aria-label': username, class: "#{profile_class} text-avatar-wrapper avatar-text text-center #{profile_size} profile-bg-#{unique_code(username)}" )
    else
       ActionController::Base.helpers.content_tag( :div, (ActionController::Base.helpers.image_tag "/assets/misc/profile_blank_#{profile_size}.gif", img_tag_options ), "role" => "presentation", "class" => profile_class, "size_type" => profile_size )
    end
  end

  def unknown_user_avatar( profile_size = :thumb, profile_class = "preview_pic", options = {} )
    img_tag_options = { :onerror => "imgerror(this)", :alt => t('user.profile_picture') }
    if options.include?(:width)
      img_tag_options[:width] = options.fetch(:width)
      img_tag_options[:height] = options.fetch(:height)
    end
    content_tag( :div, (image_tag "/assets/misc/profile_blank_#{profile_size}.gif", img_tag_options ), "role" => "presentation", "class" => profile_class, "size_type" => profile_size )
  end

  def user_avatar_url(user, profile_size = :thumb)
    (user.avatar_url_with_expiry(profile_size, nil, 7.days.to_i) || is_user_social(user, profile_size)) if user.present?
  end

  def alert_avatar_url(integration)
    formatted_integration_name = integration.downcase.tr(' ', '-')
    if formatted_integration_name == 'custom-integration'
      "/a/assets/images/module-ams/integration-tool-logos/webhook.svg"
    elsif(formatted_integration_name == 'email')
      "/a/assets/images/module-ams/integration-tool-logos/email.svg"
    else
      "/a/assets/images/module-ams/integration-tool-logos/#{formatted_integration_name}.svg"
    end
  end

  def user_avatar_with_expiry( user, expiry = 300)
    user_avatar(user,:thumb,"preview_pic",{:expiry => expiry, :width => 36, :height => 36})
  end

  def is_user_social( user, profile_size )
    "#{asset_host_url}/assets/misc/profile_blank_#{profile_size}.gif"
  end

  # User details page link should be shown only to agents and admin
  def link_to_user(user, options = {})
    return if user.blank?

    privilege_options = {}
    privilege_options[:workspace_id] = options.delete(:workspace_id) if options[:workspace_id].present?
    if privilege?(:view_contacts, nil, options: privilege_options)
      default_opts = { :class => "username",
                       :rel => "contact-hover",
                       "data-contact-id" => user.id,
                       "data-contact-url" => hover_card_itil_requester_path(user)  }

      str = link_to(options[:avatar] ? user_avatar(user) : h(user.deactivated_name_with_crown_without_suffix.html_safe), user, default_opts.merge(options))
      return str
      # link_to(h(user.display_name), user, options)
    else
      content_tag(:strong, h(user.deactivated_name_with_crown_without_suffix.html_safe), options)
    end
  end

  # Get Pref value for individual portal
  def portal_pref(item, type)
   color = current_account.main_portal_from_cache[:preferences].fetch(type, '')
   if !item[:preferences].blank?
     color = item[:preferences].fetch(type, '')
   end
   sanitize(color)
 end

 # def get_time_in_hours seconds
 #   sprintf( "%0.02f", seconds/3600)
 # end

 def get_time_in_hours seconds
  hh = (seconds/3600).to_i
  mm = ((seconds % 3600)/60.to_f).round

  hh.to_s.rjust(2,'0') + ":" + mm.to_s.rjust(2,'0')
 end

 def get_total_time time_sheets
   total_time_in_sec = time_sheets.collect{|t| t.running_time}.sum
   return get_time_in_hours(total_time_in_sec)
 end

  def get_app_config(app_name)
    installed_app = get_app_details(app_name)
    return installed_app.configs[:inputs] unless installed_app.blank?
  end

  def is_application_installed?(app_name)
    installed_app = get_app_details(app_name)
    return !(installed_app.blank?)
  end

  def get_app_details(app_name)
    current_account.installed_app_data(app_name)
  end

  #This one checks for installed apps in account
  def dropbox_app_key
    app = installed_apps[:dropbox]
    app.configs[:inputs]['app_key']  unless (app.blank?)
  end

  def installed_apps
    @installed_apps ||= current_account.installed_apps_hash
  end

  def cloud_files_installed?
    (installed_apps.keys & Integrations::Constants::CLOUD_APPS) if (installed_apps.keys & Integrations::Constants::CLOUD_APPS).present?
  end

  def cloud_files_installed_for_support?
    ((installed_apps.keys & Integrations::Constants::SUPPORT_CLOUD_APPS).presence)
  end

  def get_app_widget_script(app_name, widget_name, liquid_objs)
    installed_app = installed_apps[app_name.to_sym]
    if installed_app.blank? or installed_app.application.blank?
      return ""
    else
      widget = installed_app.application.widget
      widget_script(installed_app, widget, liquid_objs)
    end
  end

  def widget_script(installed_app, widget, liquid_objs)
    replace_objs = liquid_objs || {}
    replace_objs = replace_objs.merge({"current_user"=>current_user})
    # replace_objs will contain all the necessary liquid parameter's real values that needs to be replaced.
    replace_objs = replace_objs.merge({installed_app.application.name.to_s => installed_app, 'installed_app' => (InstalledAppDrop.new installed_app), "application" => installed_app.application, 'account_id' => current_account.id, 'portal_id' => current_portal.id}) unless installed_app.blank?# Application name based liquid obj values.
    Liquid::Template.parse(widget.script).render(replace_objs, filters: [Integrations::FdTextFilter]).html_safe  # replace the liquid objs with real values.
  end

  def construct_ui_element(object_name, field_name, field, field_value = "", installed_app=nil, form=nil,disabled=false)
    field_label = t(field[:label])
    dom_type = field[:type]
    required = field[:required]
    rel_value = field[:rel]
    url_autofill_validator = field[:validator_type]
    ghost_value = field[:autofill_text]
    encryption_type = field[:encryption_type]
    placeholder = field[:placeholder] || nil
    element_class   = " #{ required ? 'required' : '' }  #{ url_autofill_validator ? url_autofill_validator : '' } #{ dom_type }"
    field_label    += " #{ required ? '<span class="required_star">*</span>' : '' }"
    object_name     = "#{object_name.to_s}"
    label = label_tag object_name + '_' + field_name, field_label.html_safe
    dom_type = dom_type.to_s

    case dom_type
      when 'text', 'number', 'email', 'multiemail' then
        field_value = field_value.to_s.split(ghost_value).first unless ghost_value.blank?
        element = label + text_field(object_name, field_name, :disabled => disabled, :class => element_class, :value => field_value, :rel => rel_value, :placeholder => placeholder, 'data-ghost-text' => ghost_value)
        element << hidden_field(object_name , :ghostvalue , value: ghost_value) unless ghost_value.blank?
      when 'password' then
        pwd_element_class = " #{ required ? 'required' : '' }  text"
        element = label + password_field(object_name, field_name, type: 'password', class: pwd_element_class, value: field_value)
        element << hidden_field(object_name , 'encryptiontype' , value: encryption_type) unless encryption_type.blank?
      when 'paragraph' then
        element = label + text_area(object_name, field_name, class: element_class, value: field_value)
      when 'dropdown' then
        choices = [];i = 0
        field[:choices].each do |choice|
          choices[i] = choice.kind_of? Array ? [t(choice[0]), choice[1]] : t(choice); i = i + 1
        end
        element = label + select(object_name, field_name, choices, {class: element_class, selected: field_value}, {disabled: disabled})
      when 'custom' then
        rendered_partial = (render partial: field[:partial], locals: {installed_app: installed_app, f: form})
        element = "#{label} #{rendered_partial}"
      when 'hidden' then
        element = hidden_field(object_name , field_name , value: field_value)
      when 'checkbox' then
        element = content_tag(:div, check_box(object_name, field_name, class: element_class, checked: field_value == '1' ) + '  ' + field_label.html_safe)
      when 'html_paragraph' then
        element = label + text_area(object_name, field_name, value: field_value)
    end
    element.html_safe
  end

  def construct_ticket_element(form_builder, object_name, field, field_label, dom_type, required, field_value = '', field_name = '', in_portal = false, is_edit = false, pl_value_id = nil, scoped_to_workspace = false, workspace_id = nil)
    dom_type = determine_ticket_dom_type(field, dom_type)
    field_value = determine_ticket_field_value(field, field_value)
    element_class = build_ticket_element_class(required, dom_type, field, object_name)
    field_label = build_ticket_field_label(field_label, required, dom_type, is_edit)
    field_name = determine_ticket_field_name(field_name, field)
    object_name = build_ticket_object_name(object_name, field)
    label = build_ticket_label_tag(object_name, field, pl_value_id, field_label, field_name)

    element = build_ticket_element_by_dom_type(dom_type, form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)

    build_ticket_final_container(element, dom_type, field, field_name, field_value)
  end

  def construct_itil_field_element(form_builder,object_name, field, field_label, dom_type, required, field_value = "", field_name = "", in_portal = false , is_edit = false, obj = @item)
    if field.is_a?(Itil::ChangeField)
      placeholder = field.placeholder
      helptext = field.helptext
    end
    dom_type = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? "nested_field" : dom_type
    element_class   = " #{ (required && !object_name.eql?(:template_data)) ? 'required' : '' } #{ !dom_type.eql?("date") ? dom_type : '' }"
    element_class  += " required_closure" if (field.required_for_closure && !field.required && !object_name.eql?(:template_data))
    field_label = field.translated_label unless field.is_default_field?
    field_label = ( " #{'<span data-ellipsis="true">' + field_label + '</span>'} #{ (required ? '<span class="required_star">*</span>' : '')}").html_safe
    field_label   += ("<i class='ficon-info_icon ml5 tooltip fsize-14 helptext-info detail-ht' title='#{helptext}'></i>").html_safe if !obj.new_record? && helptext.present?
    field_label += "#{add_requester_field}".html_safe if dom_type == "requester" && !is_edit && (params[:action].eql?('new') || params[:action].eql?('apply_template')) || (dom_type == "requester" && params[:action].eql?('apply_workspace') && params[:page_type].nil?)
    #field_label    += " <em class='info-data'>&nbsp;(yyyy-mm-dd)</em>" if dom_type == 'date'
    # element_class += " decimal_number" if dom_type.eql?("decimal")
    field_name = (field_name.blank?) ? field.field_name : field_name
    if object_name.eql?(:template_data)
      object_name = "#{object_name.to_s}#{ ( !field.is_default_field? ) ? '[custom_field]' : '' }"
    else
      object_name = "#{object_name.to_s}#{ ( !field.is_default_field? ) ? '[custom_field_attributes]' : '' }"
    end
    label_for = field.field_name
    label_for = "#{label_for}_date" if field.is_a?(Itil::ChangeField) && (dom_type.eql? 'date') && in_portal

    label_id = nil
    if field.is_a?(Itil::ChangeField) && (dom_type.eql? 'html_paragraph') && in_portal
      mod = obj.class.name.split('::').second.downcase # module name
      label_id = "label_for_##{object_name}_#{mod}_body_attributes_#{label_for}"
    end

    label = label_tag "#{object_name}_#{label_for}", field_label, 'data-field-label' => field_name, 'id' => label_id

    case dom_type
    when "requester" then
        populate_users = field.is_a?(Itil::ChangeField) ? field.field_options&.dig(:meta, :populate_users) : current_account.agent_cannot_add_requester?;
        url = populate_users ? search_autocomplete_requesters_path : itil_agents_search_autocomplete_index_path
        locals = {field: field, url: "#{url}", object_name: object_name,
                  department_search: department_search_enabled?, placeholder: placeholder.to_s}
        content = content_tag(:div, render(:partial => "/shared/autocomplete_email", :locals => locals))
        content+= content_tag(:div, helptext,{:class => :"helptext-info"}) if obj.new_record? && helptext
        element = content_tag(:div, label + content, :class => 'requester-email clearfix')
        element+= hidden_field(object_name, :requester_id, :value => obj.requester_id)
        element+= label_tag("", "#{add_requester_field}".html_safe,:class => 'hidden') if is_edit
      when "email" then
        element = label + text_field(object_name, field_name, :class => element_class, :value => field_value, :"data-domhelper-name" => field_name)
        element = add_cc_field_tag element ,field if (field.portal_cc_field? && !is_edit && controller_name.singularize != "feedback_widget") #dirty fix
        element += add_name_field unless is_edit
      when "text", "number", "decimal" then
        if field.field_type.eql?("default_planned_effort")
          element_class += " effort_format"
          placeholder = I18n.t('workload-management.effort_placeholder') if placeholder.blank?
        end
        element = label + text_field(object_name, field_name, class: element_class, value: field_value, "data-domhelper-name": field_name, "data-field-name": field_name, placeholder: placeholder)
      when "paragraph" then
        element = label + text_area(object_name, field_name, class: element_class, value: field_value, rows: "5", "data-domhelper-name": field_name, placeholder: placeholder, "data-field-name": field_name)
      when "dropdown" then
        options = {class: element_class, "data-domhelper-name": field_name, "data-field-name": field_name}
        html_opts = {selected: field_value}
        html_opts[:include_blank] = INCLUDE_BLANK if field.field_type.eql?("custom_dropdown".freeze)
        html_opts[:include_blank] = placeholder if placeholder.present?
        if (field.field_type == "default_status" and in_portal)
          element = label + select(object_name, field_name, field.visible_status_choices, html_opts,options)
        elsif field.field_type.eql?("default_change_type")
          element = label + select(object_name, field_name, Itil::ChangeTypeUtils.type_list(obj), html_opts,options)
        elsif field.field_type.eql?('default_workspace')
          if object_name.eql?('child_ticket')
            choices = @child_ticket_workspaces.collect { |ws| [CGI.unescapeHTML(ws.name), ws.display_id, ws.ws_option_data_attrs] }
          else
            # need to fetch only IT workspaces for requester change creation.
            choices = in_portal ? Workspace.dropdown_choices_for_portal(obj, restrict_to_portal: true) : field.html_unescaped_choices(obj)
          end
          element = label + select(object_name, field_name, choices, html_opts, options)
        else
          element = label + select(object_name, field_name, field.html_unescaped_choices(obj), html_opts,options)
        end
      when "dropdown_blank" then
        if field.field_type.eql?("default_department".freeze)
          if department_search_enabled?
            department = current_account.departments.find_by(id: field_value) unless field_value.blank?
            element = label + render(partial: "/itil/departments/department_scripts", locals: { department: (department || obj.try(:department)), id: "#{object_name}_#{field_name}", allowclear: (obj.new_record? ? true : false) })
            element += text_field(object_name, field_name, class: element_class, value: "")
          else
            blank_val = placeholder.present? ? placeholder : INCLUDE_BLANK
            options = {selected: field_value, include_blank: blank_val}
            element = label + select(object_name, field_name, field.html_unescaped_choices(obj), options, {class: element_class, "data-domhelper-name": field_name, "data-field-name": field_name})
          end
        elsif field.lookup_field? || field.multi_lookup_field?
          element = label + construct_lookup_field(field, object_name, field_name, element_class, field_value, field.multi_lookup_field?)
        elsif field.multi_select_field? && field.is_a?(Itil::ChangeField)
          selected_value = field_value.present? ? field_value.map { |x| x[:id].to_s } : []
          options = { selected: selected_value }
          html_opts = { class: "#{element_class} select2 multiple change_ms_field", multiple: true, "data-domhelper-name": field_name, "data-field-name": field_name }
          html_opts[:placeholder] = placeholder if placeholder.present?
          element = label + select(object_name, field_name, field.html_unescaped_choices(obj), options, html_opts)
        else
          blank_val = placeholder.present? ? placeholder : INCLUDE_BLANK
          options = {selected: field_value, include_blank: blank_val}
          #Disable the deactive agent choice value if it is deactive agent
          options[:disabled] = field_value if field.field_type.eql?('default_agent') && field_name.eql?('owner_id') && obj.owner&.deactivated_agent?
          field_choices = field.choices(obj, workspace: obj.workspace)
          element = label + select(object_name, field_name, field_choices, options, {class: element_class, "data-domhelper-name": field_name, "data-field-name": field_name})
        end
      when "nested_field" then
        options = {selected: field_value}
        if field.is_a?(Itil::ChangeField)
          options[:include_blank] = field.placeholder.present? ? field.placeholder : INCLUDE_BLANK
          l2_placeholder = field.level2_placeholder.present? ? field.level2_placeholder : INCLUDE_BLANK
          options[:sub_cat_default] = "<option value='' class='dd-placeholder'>#{l2_placeholder}</option>"
          l3_placeholder = field.level3_placeholder.present? ? field.level3_placeholder : INCLUDE_BLANK
          options[:item_cat_default] = "<option value='' class='dd-placeholder'>#{l3_placeholder}</option>"
        else
          options[:include_blank] = INCLUDE_BLANK
        end
        element = label + nested_field_tag(object_name, field_name, field, options, {class: element_class, 'data-domhelper-name': field_name, 'data-field-name': field_name}, field_value, in_portal, required)
      when "hidden" then
        element = hidden_field(object_name , field_name , :value => field_value)
      when "checkbox" then
        checkbox_element = ( required ? ( check_box_tag(%{#{object_name}[#{field_name}]}, 1, !field_value.blank?, { class: element_class, 'data-domhelper-name': field_name , 'data-field-name': field_name})) :
                                                                   ( check_box(object_name, field_name, class: element_class, 'data-domhelper-name': field_name, checked: field_value, 'data-field-name': field_name) ) )
        element = content_tag(:div, (checkbox_element + label).html_safe, class: 'checkbox-group')
      when "html_paragraph" then
        element_class += " required_redactor" if (required && !object_name.eql?(:template_data.to_s))
        mod = obj.class.name.split('::').second.downcase
        id,name = "#{object_name}_#{mod}_body_attributes_description_html", "#{object_name}[#{mod}_body_attributes][description_html]"
        form_builder.fields_for("#{mod}_body".to_sym, obj.send("#{mod}_body") ) do |builder|
          element = label + builder.text_area(field_name, rows: 20, cols: 40, :class => element_class, :value => field_value, :"data-wrap-font-family" => true, :id => id, :name => name, :placeholder => placeholder)
        end
      when "date" then
        element_class   = "#{ (required && !object_name.eql?(:template_data.to_s) && !object_name.eql?("template_data[custom_field]") ) ? 'required' : '' }"
        element_class  += "required_closure" if (field.required_for_closure && !field.required && !object_name.eql?(:template_data.to_s))
        unless field.field_type.eql?("custom_date")
          element_class += " itil_default_date"
        end

        element = label + content_tag(:div,
                                      content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, 'date') != '' || account_date_format(field_value, 'time') != '') ? 'active' : '')) +
                                        text_field(object_name, "#{field_name}_date", class: "datepair #{element_class} date", placeholder: placeholder_format,
                                                   value: account_date_format(field_value, 'date'), 'data-domhelper-name': "#{field_name}_date", 'data-field-name': "#{field_name}_date") +
                                        text_field(object_name, "#{field_name}_time", class: "datepair #{element_class} time_input", placeholder: 'HH:MM',
                                                   value: account_date_format(field_value, 'time'), 'data-domhelper-name': "#{field_name}_time", 'data-field-name': "#{field_name}_time"), class: 'date_time_box', "data-domhelper-name": field_name
        )
      when 'content' then
        return if !in_portal && !field.field_options.dig(:meta, :display_to_agents)
        element = CGI.unescapeHTML(field.field_options.dig(:content_details)).html_safe
    end
    element += content_tag(:div, helptext, {class: "helptext-info"}) if obj.new_record? && helptext && !dom_type.eql?("requester") && !dom_type.eql?('content')
    fd_class = "#{((dom_type == "date") ? "small mkpDate" : dom_type)} #{ field.field_type } field"
    fd_class << ' dynamic_lookup' if field.is_a?(Itil::ChangeField) && field.all_lookup_field? && field&.data_source != LookupFields::Constants::DATA_SOURCES[0][0] # Adding this for MKP support for dynamic lookup fields
    content_tag :li, element, {class: fd_class, data: {original_value: field_value, field_section: field_name}}
  end

  def check_cmdb_privilege
    ((privilege?(:view_contracts) && feature?(:contract)) || privilege?(:view_ci))
  end

  def get_cmdb_index
    privilege?(:view_ci) ? cmdb_items_path : cmdb_contract_filter_default_path(filter_name: "active")
  end

  def check_contracts_privilege
    (any_workspace_privilege?(:view_contracts) && feature?(:contract))
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Naming/UncommunicativeMethodParamName
  def construct_section_fields(form_builder, field, is_edit, item, required, obj_name = :helpdesk_ticket, show_content = false, scoped_to_workspace = false, workspace_id = nil)
    section_container = ""
    field.picklist_values.includes(:section =>[:section_fields =>[:base_field]]).each do |picklist|
      next if picklist.section.blank?
      section_elements = ""
      picklist.section_ticket_fields.each do |section_tkt_field|
       unless section_tkt_field.field_type.eql?("custom_content")
        if is_edit || params[:template_form] || required
          section_field_value = item.field_value(section_tkt_field.field_name)
          section_field_value = Time.zone.parse(section_field_value) if item.is_a?(Itil::FormTemplate) && section_tkt_field.dom_type.eql?("date") && section_field_value
          section_field_value = nested_ticket_field_value(item,
                                  section_tkt_field) if section_tkt_field.field_type == "nested_field"
        elsif !params[:topic_id].blank?
          section_field_value = item[section_tkt_field.field_name]
        end
       end
       section_tkt_field.field_options.stringify_keys! if section_tkt_field.field_options
       if (section_tkt_field.field_type.eql?("custom_content") && section_tkt_field.field_options["visible_to_agents"] && show_content) || !(section_tkt_field.field_type.eql?("custom_content"))
        field_label = CustomTranslate.label(section_tkt_field.label).html_safe
        section_elements += construct_ticket_element(form_builder, obj_name,
                                                        section_tkt_field,
                                                        field_label,
                                                        section_tkt_field.dom_type,
                                                        section_tkt_field.required,
                                                        section_field_value,
                                                        "",
                                                        false,
                                                        is_edit,
                                                        picklist.id.to_s,
                                                        scoped_to_workspace,
                                                        workspace_id)
       end
      end
      section_container += text_area_tag "", content_tag(:ul, section_elements.html_safe.gsub("</textarea>", "&lt/textarea&gt"),
                                                               :class => "ticket_section"),
                                            :id => "picklist_section_#{picklist.id}",
                                            :disabled => true,
                                            :class => "hide"
    end
    section_container
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Naming/UncommunicativeMethodParamName

  def add_cc_field_tag element , field
    if current_user && current_user.agent?
      element  = element + content_tag(:div, render(:partial => "/shared/cc_email_all", :formats => [:html]))
    elsif current_user && current_user.customer? && field.all_cc_in_portal?
      element  = element + content_tag(:div, render(:partial => "/shared/cc_email_all", :formats => [:html]))
    end
    element
  end

  def add_requester_field
    render(partial: "itil/shared/add_requester") if params[:format] != 'widget' && !current_account.agent_cannot_add_requester?
  end

  def add_name_field
    content_tag(:li, (content_tag(:div, render(:partial => "/shared/name_field"))).to_s,
                :id => "name_field", :class => "hide") unless current_user
  end

  # The field_value(init value) for the nested field should be in the the following format
  # { :category_val => "", :subcategory_val => "", :item_val => "" }
  def nested_field_tag(_name, _fieldname, _field, _opt = {}, _htmlopts = {}, _field_values = {}, in_portal = false, required)
    paginated = (_htmlopts[:"data-pagination"] && (_field_values.nil? || (_field_values[:category_val].is_a?Hash)))

  _javascript_opts = {
      :initValues => _field_values,
      :disable_children => false
    }.merge!(_opt)

    _javascript_opts[:data_tree] = _field.translated_nested_choices unless paginated
    label_source = (!in_portal)? :label : :label_in_portal

    if paginated
       _field_values ||= {category_val: {},subcategory_val: {},item_val: {}}
       category_val, category_id = _field_values[:category_val][:val].to_s,  _field_values[:category_val][:picklist_id].to_s
       sub_category_val, sub_category_id = _field_values[:subcategory_val][:val].to_s, _field_values[:subcategory_val][:picklist_id].to_s
       item_val, item_id = _field_values[:item_val][:val].to_s,_field_values[:item_val][:picklist_id].to_s if _field_values[:item_val]
       field_type = (_field.field_type.eql? "default_category") ? CommonConstants::FIELD_TYPES_BY_NAME[:category_field] : CommonConstants::FIELD_TYPES_BY_NAME[:custom_field]
      cat_opts = {
        :"data-default-value" => CGI.unescapeHTML(CustomTranslate.label(category_val)),
        :"data-default-id" => category_val,
        :"data-remote-url" => "#{API_V2_PATH}/ticket_field_finder/fetch_choices?field_type=#{field_type}&field_id=#{_field.id}",
        :"data-child" => _field_values[:category_val][:child_exist]
      }
      cat_opts[:id] = gsub_id("#{_name}_#{_fieldname}_#{_opt[:pl_value_id]}") if _opt[:pl_value_id]
      _category = text_field(_name, _fieldname, _htmlopts.merge(cat_opts))
      _field.translated_nested_levels.each do |l|
        id = gsub_id(_name +"_"+ l[:name])
        id.concat("_").concat(_opt[:pl_value_id]) if _opt[:pl_value_id]
        _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = id
        _javascript_opts[:paginated] = paginated
        _label_value = (l[label_source]).html_safe
        value = (l[:level] == 2) ? sub_category_val : item_val
        field_helper_name = "#{_fieldname}_level_#{l[:level]}"
        cat_opts = {
          :"data-nested-level" => true,
          :"data-domhelper-name" => l[:name],
          "data-field-name": field_helper_name,
          :"data-default-value" => CGI.unescapeHTML(CustomTranslate.label(value)),
          :"data-default-id" => value,
          :"data-parent-id" => (l[:level] == 2) ? category_id : sub_category_id,
          :"data-remote-url" => "#{API_V2_PATH}/ticket_field_finder/fetch_choices?field_type=#{field_type}&field_id=#{_field.id}&level=#{l[:level]}&parent_field_id=#{_field.id}",
          :"data-child" => (l[:level] == 2) ? _field_values[:subcategory_val][:child_exist] : ""
        }
        cat_opts[:id] = gsub_id("#{_name}_#{l[:name]}_#{_opt[:pl_value_id]}") if _opt[:pl_value_id]
        _category += content_tag :div, + (label_tag (_label_value), nested_field_span(_label_value, required), 'data-field-label' => field_helper_name) + text_field(_name, l[:name],  _htmlopts.merge(cat_opts)), class: "level_#{l[:level]}", 'data-field-section':  field_helper_name
      end
      _fieldname = _fieldname.concat("_").concat(_opt[:pl_value_id]) if  _opt[:pl_value_id]
      (_category + javascript_tag("jQuery('##{gsub_id(_name +"_"+ _fieldname)}').paginated_nested_select_tag(#{_javascript_opts.to_json});")).html_safe
    else
      _category = select(_name, _fieldname, _field.html_unescaped_choices, _opt, _htmlopts)
      _field.translated_nested_levels.each do |l|
        _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = gsub_id(_name +"_"+ l[:name])
        _label_value = (l[label_source]).html_safe
        field_helper_name = "#{_fieldname}_level_#{l[:level]}"
        _htmlopts[:"data-domhelper-name"] = l[:name]
        _htmlopts[:"data-field-name"] = field_helper_name
        _category += content_tag :div, + (label_tag (_label_value), nested_field_span(_label_value, required), 'data-field-label' => field_helper_name) + select(_name, l[:name], [], _opt, _htmlopts), class: "level_#{l[:level]}", 'data-field-section':  field_helper_name
       end
      (_category + javascript_tag("jQuery('##{gsub_id(_name + "_" + _fieldname)}').nested_select_tag(#{_javascript_opts.to_json});")).html_safe
    end
  end

  def gsub_id(text)
    text.gsub('[','_').gsub(']','')
  end

  def nested_field_span(label,required)
    field_label = label.html_safe
    field_label = '<span data-ellipsis="true">'+ field_label+'</span>'
    field_label += '<span class="required_star">*</span>'.html_safe if required
    return field_label.html_safe
  end

  def construct_ticket_text_element(object_name, field, field_label, dom_type, required, field_value = "", field_name = "")
    field_name      = (field_name.blank?) ? field.field_name : field_name
    object_name     = "#{object_name.to_s}#{ ( !field.is_default_field? ) ? '[custom_field]' : '' }"
    label = label_tag "#{object_name}_#{field.field_name}", field_label, class: "name_label"
    if(Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type))
      unless field_value[:category_val].blank?
        element = label + label_tag(field_name, field_value[:category_val], :class => "value_label")
        field.translated_nested_levels.each do |l|
          _name = label_tag("", l[:label_in_portal], :class => "name_label")
          _field_value = field_value[(l[:level] == 2) ? :subcategory_val : (l[:level] == 3) ? :item_val : ""]
          _value = label_tag(field_name, _field_value, :class => "value_label")
          element += content_tag(:div, _name + _value, :class => "tabbed") unless (_field_value.blank? || field_value[:subcategory_val].blank?)
        end
      end
    elsif(field.field_type == "default_status")
      field_value = field.dropdown_selected(field.all_status_choices, field_value) if(dom_type == "dropdown") || (dom_type == "dropdown_blank")
      element = label + label_tag(field_name, field_value, :class => "value_label")
    elsif field.field_type == "custom_date"
      options = {include_year: true}
      options[:format] = :short_day_with_week if field.date_only?
      element = label + label_tag(field_name, field_value && formated_date(field_value,options), :class => "value_label")
    else
      field_value = field.dropdown_selected(field.html_unescaped_choices, field_value) if(dom_type == "dropdown") || (dom_type == "dropdown_blank") && !field.multi_select_field?
      element = label + label_tag(field_name, field_value, :class => "value_label")
    end
    element unless display_tag?(element,field,field_value)
  end

  def display_tag?(element, field, field_value)
    element.blank? || field_value.nil? || field_value == "" || (!field_value.is_a?(Time) && field_value == INCLUDE_BLANK) || ((field.field_type == "custom_checkbox") && !field_value)
  end

  def pageless(total_pages, url, message=t("loading.items"), params = {}, data_type = "html")
    opts = {
      :totalPages   => total_pages,
      :url          => url,
      :loaderMsg    => message,
      :params       => params,
      :currentPage  => 1,
      :dataType     => data_type
    }
    javascript_tag("jQuery('#Pages').pageless(#{opts.to_json});")
  end

  def load_more(opts = {})
    javascript_tag("setTimeout(function(){jQuery('#{opts[:container]}').loadmore(#{opts.to_json})}, 500);")
  end

  def render_page
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
      format.js
    end
  end

  def email_regex
    AccountConstants::EMAIL_SCANNER.source
  end

  def nodejs_url namespace
    nodejs_port = Rails.env.development? ? 5000 : (request.ssl? ? 2050 : 1050)
    "#{request.protocol}#{request.host}:#{nodejs_port}/#{namespace}"
  end

  def sandbox_prod_header_message
    content = begin
      if current_account.instance_management_enabled? && current_account.cloned_account?
        msg_type = request.path.include?('/admin/automators') ? 1 : 2
        I18n.t("instance_management.supported_mods_message_#{msg_type}")
      else
        link = "<a href='#{current_account.get_sandbox_full_url}' target='_blank'> #{I18n.t('admin.home.index.sandbox')} </a>"
        "#{I18n.t('sandbox.prod_sandbox_header_message', link: link)}"
      end
    end
    "<div class='prod-sandbox-notice text-center hide'>#{content}</div>".html_safe
  end

  def assumed_identity_message
    _output = []
    if current_user && is_assumed_user?
      _output << %( <div class="alert-assume-agent alert-solid"> )
      _output << %( #{t('header.assumed_text')} <b> #{current_user.name}</b> - )
      _output << link_to(t('revert_identity_link_msg'), revert_identity_users_path, :class => "link")
      _output << %( </div> )
    end
    _output.join("").html_safe
  end

  def get_logo
    logo_url(@account.main_portal_from_cache)
  end

  def get_base_domain
    AppConfig['base_domain'][Rails.env]
  end

  # Used for analytics - Userpilot tracking.
  def userpilot_token
    AppConfig['analytics']['userpilot_token']
  end

  def script_vars
    javascript_tag(
      %(PROFILE_BLANK_THUMB_PATH = '#{asset_path('misc/profile_blank_thumb.gif')}';
      PROFILE_BLANK_MEDIUM_PATH = '#{asset_path('misc/profile_blank_medium.gif')}';
      KBASE_NOTIFICATION_PATH = '#{asset_path('misc/solutions.svg')}';
      SPACER_IMAGE_PATH = '#{spacer_image_url}';
      FILLER_IMAGES = {
        imageLoading : '#{asset_path('animated/image_upload_placeholder.gif')}'
      };
      cloudfront_host_url = '#{asset_host_url}';)
    )
  end

  def ticket_url(ticket_id)
    send("#{namespace_application}_ticket_path", ticket_id)
  end

  def set_escape_liquid_attributes(object)
    object.escape_liquid_attributes = true
  end

  def get_path_prefix(parent_name)
    case parent_name
    when :ticket
      "helpdesk_"
    when :group
      "edit_"
    when :project
      ""
    else
      "itil_"
    end
  end

  def itil_comment_path(args_hash)
    parent_name = args_hash['parent_type'].demodulize.downcase
    path_prefix = get_path_prefix(parent_name.to_sym)
    path = send("#{path_prefix}#{parent_name}_path", args_hash['parent_id'])
    type = args_hash['comment_id'].blank? ? "" : "#" + args_hash['comment_type'].pluralize.downcase
    link_to(args_hash['comment_type'] == 'task' ? "#{args_hash['task_name']}" + (args_hash['task_id'] ? " (#{current_account.ticket_id_delimiter}#{args_hash['task_id']})" : '' ) : "#{args_hash['comment_type'].capitalize}", "#{path}#{type}")
  end

  def nudge_mobile_app_notification?
    days_after_last_login = BaseRedis.get_key(Redis::RedisKeys::TIME_GAP_FOR_MOBILE_APP_DOWNLOAD_NOTIFICATION)&.to_i || 30
    # return nil if no login via App OR days spent after the last logged-in via App
    user_last_app_login_in_days = current_user.last_app_login_time.nil? ? nil : (Time.now.utc.to_i - (Time.parse(current_user.last_app_login_time).to_i)) / (60 * 60 * 24)
    return user_last_app_login_in_days.nil? || user_last_app_login_in_days >= days_after_last_login
  end

  def user_notification_prefs
    user_notification_prefs = { service_request_approval: true, service_request_decision: true, change_request: true,
      change_request_decision: true, contract_request: true, contract_decision: true, ticket_created: false,
      customer_response_created: true, private_note_created: true, public_note_created:true, ticket_assigned_to_group: true, ticket_assigned: true, ticket_status_updated: true, article_request: true,
      article_request_decision: true, knowledge_cue_refreshed: true, ticket_shared: true, category_move_completed: true}

    if current_user.access_new_gen_pm?
      user_notification_prefs[:discussion_on_assigned_task] = true
      user_notification_prefs[:discussion_on_mentioned_task] = true
    end

    user_notification_prefs.except!(:change_request) unless feature?(:itil_modules)
    user_notification_prefs.except!(:change_request_decision) if !(current_user.agent? && feature?(:itil_modules))
    user_notification_prefs.except!(:service_request_decision, :ticket_assigned_to_group, :ticket_assigned) if !current_user.agent?
    user_notification_prefs.except!(:contract_request) if !(current_user.agent? && feature?(:contract) && current_user.privilege?(:view_contracts))
    user_notification_prefs.except!(:contract_decision) if !(current_user.agent? && feature?(:contract) && current_user.privilege?(:manage_contracts))
    user_notification_prefs.except!(:article_request) if !(feature?(:solution_approvals) && current_user.agent? && current_user.privilege?(:view_solutions))
    user_notification_prefs.except!(:article_request_decision) if !(feature?(:solution_approvals) && current_user.agent? && current_user.privilege?(:publish_solution))
    user_notification_prefs.except!(:knowledge_cue_refreshed) if !(feature?(:kbase_insights_onboard) && current_user.agent? && current_user.privilege?(:view_manage_knowledge_cues))
    user_notification_prefs.except!(:category_move_completed) unless Account.current&.itsm_category_hierarchy?
    user_notification_prefs.slice!(*AgentConstants::BUSINESS_AGENT_ALLOWED_IRIS_NOTIFS) if User.current.business_agent?

    if current_account.journeys_enabled?
      Journeys::Util.iris_notifications.each do |key|
        user_notification_prefs[key] = true
      end
    end

    user_notification_prefs.inject([]) { |result, (key, value)| result.push({ text: key.to_s, default: value }) }
  end

  def delegator_name(delegator_hash)
    delegator = current_account.all_users.find_by(id: delegator_hash["delegator_id"])
    link_to(h(delegator), delegator)
  end

  def service_catalog_path
    catalog_request_items_path
  end

  def purchase_orders_path
    "/a/purchase_orders/new"
  end

  def marketplace_path
    "/a/admin/marketplace/gallery"
  end

  def employee_onboarding_path
    "/support/employee_onboarding/new"
  end

  def employee_offboarding_path
    "/support/employee_offboarding/new"
  end

  def journeys_path
    "/support/journeys"
  end

  def marketplace_route_link(title, url, options = {}, ember_route = nil)
     pjax_link_to(title, url, options, Ember::Constants::ROUTES[:gallery])
  end

  def itil_mod_add_button_html(mod, val)
    item_html = new_item_header_html(I18n.t("breadcrumb.#{mod}_singular"), I18n.t("itil.#{mod}.#{mod}_text"))
    %(
      <li>
        <a title='#{t("itil.#{mod}.new.title")}' href='#{send("new_itil_#{mod}_path")}'>
          <div class="nav_new_icon_container">
            <i class="i-#{val}"></i>
          </div>
          #{item_html}
        </a>
      </li>
    )
  end

  def new_item_header_html(title, desc, options = {})
    tag_name = options[:tag_name]
    <<~HTML.squish
      <div class="nav_new_details_container">
        <div class="nav_new_details esm">
          <span>#{title}</span>
          #{'<span class="' + tag_name + '"></span>' if tag_name}
        </div>
        <div class='nav_new_details_text esm ellipsis' title='#{desc}'>#{desc}</div>
      </div>
    HTML
  end

  D42_ITAM_BUTTONS = [
    { key: :device, path: '/itam/core/device/add', privilege: :manage_ci, feature: :hardware_asset_management, icon: 'device', title_key: 'device', subtitle_key: 'device_text' },
    { key: :software, path: '/itam/core/software/add', privilege: :manage_ci, feature: :software_asset_management, icon: 'software', title_key: 'software', subtitle_key: 'software_text' },
    { key: :resource, path: '/itam/core/asset/add', privilege: :manage_ci, feature: :hardware_asset_management, icon: 'physical_asset', title_key: 'physical_asset', subtitle_key: 'physical_asset_text' }
  ].freeze

  def add_cmdb_assets_button(headers)
    if itam_powered_from_d42?
      add_d42_itam_buttons(headers)
    else
      add_legacy_cmdb_assets_button(headers)
    end
  end

  def add_d42_itam_buttons(headers)
    D42_ITAM_BUTTONS.each do |button|
      next unless current_account.features_included?(button[:feature])
      next unless any_workspace_privilege?(button[:privilege])

      title_text = I18n.t("cmdb.d42_title.#{button[:title_key]}")
      subtitle_text = t("create_new.#{button[:subtitle_key]}")
      item_html = new_item_header_html(title_text, subtitle_text)

      headers << %(
        <li>
          <a title='#{title_text}' href='#{button[:path]}'>
            <div class="nav_new_icon_container">
              <i class="i-#{button[:icon]}"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
    end
  end

  def add_legacy_cmdb_assets_button(headers)
    return unless any_workspace_privilege?(:manage_ci)

    translation_key = ci_type_to_asset_type("ci")
    item_html = new_item_header_html(
      I18n.t("breadcrumb.#{translation_key}_singular"),
      I18n.t("cmdb.assets.asset_text")
    )
    headers << %(
      <li>
        <a title='#{t("create_new.#{translation_key}")}' href='#{new_cmdb_item_path}'>
          <div class="nav_new_icon_container">
            <i class="i-assets"></i>
          </div>
          #{item_html}
        </a>
      </li>
    )
  end

  def add_contract_button(headers)
    return unless any_workspace_privilege?(:manage_contracts)

    translation_key = "contract"
    item_html = new_item_header_html(
      I18n.t("breadcrumb.#{translation_key}_singular"),
      I18n.t("cmdb.contract.contract_text")
    )
    headers << %(
      <li>
        <a title='#{t("create_new.#{translation_key}")}' href='#{new_cmdb_contract_path}'>
          <div class="nav_new_icon_container">
            <i class="i-contract"></i>
          </div>
          #{item_html}
        </a>
      </li>
    )
  end

  def add_purchase_order_button(headers)
    item_html = new_item_header_html(I18n.t('breadcrumb.purchase_order'), I18n.t('purchase_orders.purchase_order_text'))
    headers << %(
        <li>
          <a href="#{purchase_orders_path}" title="#{t('create_new.purchase_order')}" >
            <div class="nav_new_icon_container">
              <i class="i-purchase_order"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  def add_onboarding_request_button(headers)
    item_html = new_item_header_html(I18n.t('admin.workflow.placeholders.onboarding_request'), I18n.t('support.employee_onboarding.onboarding_request_text'), {tag_name: "ficon-new_window1"})
    headers << %(
        <li>
          <a href="#{employee_onboarding_path}" title="#{t('create_new.employee_onboarding')}" target="_blank">
            <div class="nav_new_icon_container">
              <i class="i-employee_onboarding"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  def add_journeys_button(headers)
    item_html = new_item_header_html(I18n.t('portal.journey.journey_request'), I18n.t('portal.journey.initiate_journey_request'), {tag_name: "ficon-new_window1"})
    headers << %(
        <li>
          <a href="#{journeys_path}" title="#{t('create_new.journeys')}" target="_blank">
            <div class="nav_new_icon_container">
              <i class="i-journeys"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  def add_offboarding_request_button(headers)
    item_html = new_item_header_html(I18n.t('admin.workflow.placeholders.offboarding_request'), I18n.t('support.employee_offboarding.offboarding_request_text'), {tag_name: "ficon-new_window1"})
    headers << %(
        <li>
          <a href="#{employee_offboarding_path}" title="#{t('create_new.employee_offboarding')}" target="_blank">
            <div class="nav_new_icon_container">
              <i class="i-employee_offboarding"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  def add_create_fr_project_button(headers)
    item_html = new_item_header_html(I18n.t('breadcrumb.project_singular'), I18n.t('project.project_text'))
    headers << %(
        <li>
          <a title='#{t("create_new.fr_project")}' href='/a/project_management/new'>
            <div class="nav_new_icon_container">
              <i class="i-project"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  def add_invite_new_agents_button(headers)
    item_html = new_item_header_html(I18n.t('accounts.agents'), I18n.t('user_onboarding.invite_team.invite_team_v2'))
    headers << %(
        <li>
          <a href="javascript:void\(0\)" title="#{I18n.t('user_onboarding.invite_team.invite_team_v2')}"
            id="quick-menu-invite-users-trigger"
            class="trigger-invite-users">
            <div class="nav_new_icon_container">
              <i class="i-invite-users"></i>
            </div>
            #{item_html}
          </a>
        </li>
      )
  end

  # Detail pages for tickets, problems, changes & releases
  # Breadcrumb helper for item show page
  def itil_show_page_breadcrumb item
    item_link = link_to( t("breadcrumb.#{demodulize_item(item)}"), { :action => :index } )
    %(
      <div class="bread-crumb-wrap">
        <div class="bread-crumb">
          <ul>
            <li> ##{ h( item.human_display_id ) }</li>
          </ul>
        </div>
      </div>
    )
  end

  def delegator_header_message
    _output = []
    delegation = Itil::Delegation.current_delegation(current_user.id) if current_user
    is_delegate_eob_eof = !current_account.skip_delegate_eob_eof?
    if current_user && delegation
      _output << %( <div class="inner-banner alert-assume-agent alert-solid delegate-header"> )
      _output << %( #{is_delegate_eob_eof ? t('header.delegate_approvals', delegatee_name: delegation.delegatee.name) : t('header.delegator_text', delegatee_name: delegation.delegatee.name)} #{t('general.from')} #{formated_date(delegation.start_date, format: :short_day_with_time_separated)})
      _output << %( #{t('general.to')} #{formated_date(delegation.end_date, format: :short_day_with_time_separated)}) unless delegation.end_date.nil?
      _output << %( - )
      _output << link_to(t('header.turn_off'), destroy_delegate_profiles_path, method: :delete, remote: true, class: "link")
      _output << %( </div> )
    end
    _output.join("").html_safe
  end

  # usage - nested select with special cases handled
  # _field - custom field object
  # _element_name - jquery dom element you want to attach the nested rules
  # _name - name attribute of the DOM of parent select(category)
  # _opt - optional overrides
  def nestedselect_js(_field, _element_name, _name='value', _opt = {})
    _nested_fields = _field.nested_levels.each_with_object({}) { |field, hash|
      hash[field[:level]] = field
    } unless _opt[:nested_fields]
    _opts = {
      category_name: _field.name,
      choices: (_field.nested_choices unless _opt[:choices]),
      initData: {},
      nested_fields: ({
        items: {
          label: _nested_fields[3].try(:[],:label), # JS needs the label and name, even with null value
          name: _nested_fields[3].try(:[],:name)
        },
        subcategory: {
          label: _nested_fields[2][:label],
          name: _nested_fields[2][:name]
        }
      } if _nested_fields),
      type: "filter"
    }.merge!(_opt)
    javascript_tag("var filter = {}; filter.tree = new NestedField(#{_opts.delete(:choices).to_json}); jQuery('##{_element_name}').nestedselect(filter.tree, #{_opts.to_json}, '#{_name}', {});").html_safe
  end

  def account_date_format(value, type)
    return "" if value.nil?
    return formated_date(value,{:format => :short_account_date, :include_year => true}) if type.eql? "date"
    value.strftime("%H:%M")
  end

  def placeholder_format
    defined?(@placeholder_format) ? @placeholder_format : @placeholder_format = current_account.dateformat_type(:datetime_placeholder)
  end

  def action_state_attributes
    NODE_ACTION_RULES.call.flat_map do |node, config|
      next unless config[:pre_check]
      config[:actions].filter_map do |action, action_config|
        "data-#{node}-#{action}-disabled=true" if disabled?(action_config)
      end
    end.join(' ')
  end

  def sub_tab(sub_tab_arr, title, icon, tab_name)
    tabs = ''
    sub_tab_arr.each do |tab|
      tabs << itil_tab(t("header.tabs.#{tab[1].to_s}") , tab[0], false, tab[1], tab[3], false) if tab[2]
    end
    nav_icon = inline_svg_tag("nav-icons/#{icon}.svg")
    ul = "<ul role='menu' class='dropdown-menu animate' aria-label='#{title}'>
            <div class='nav-sub'>#{title}</div>
            #{tabs.to_s.html_safe}
          </ul>"
    dom = ""
    if tab_name.eql?(:tickets)
      dom = "<div id='tickets-menu-with-kanban-in-expanded-view' class='new_nav_li animate open hide-tickets-spl-menu'>
              <div class='tickets-menu-with-kanban-in-expanded-view-info menu-tab' role='menuitem' aria-expanded='true'>
                #{nav_icon}
                <span class='sub'>#{title}</span>
              </div>
              <ul role='menu' class='expanded-tickets-ul-menu' aria-label='#{title}'>
                #{tabs.to_s.html_safe}
              </ul>
            </div>"
      id = 'tickets-menu-with-kanban-in-collapsed-view'
    end
    dom += "<li class='new_nav_li animate' role='none' id=#{id}>
      <a role='menuitem' class='dropdown-toggle #{icon}' data-toggle='dropdown' title='#{title}' aria-haspopup='true' aria-label='#{title}' tabindex='0'>
        #{nav_icon}
        <span class='sub'>#{title}</span>
        <span class='ficon-more'></span>
        <span class='ficon-chevron-down'></span>
      </a>
      #{ul}
    </li>"

    return dom
  end

  def itam_powered_from_d42?
    current_account.itam_powered_from_device42?
  end

  def advanced_itam_ad_user_sync?
    itam_powered_from_d42? && current_account.ad_user_sync_for_advanced_itam?
  end

  # Visibility for the classic LNB should stay aligned with DynamicUi::LnbConstants
  # Update here and in DynamicUi::LnbPrivilege when nav privilege access changes.
  def agent_tabs
    contracts_enabled = (check_contracts_privilege)
    assets_enabled = (any_workspace_privilege?(:view_ci) && current_account.ham_enabled?)
    software_enabled = (any_workspace_privilege?(:view_ci) && current_account.sam_enabled?)
    cloud_enabled = (any_workspace_privilege?(:view_ci) && current_account.features_included?(:cmdb))
    purchase_orders_enabled = (any_workspace_privilege?(:view_purchase_orders) && feature?(:purchase_order))
    is_asset_menu_nested = [contracts_enabled, assets_enabled, software_enabled, cloud_enabled, purchase_orders_enabled].count(true) >= 2
    has_new_gen_pm = current_user&.access_new_gen_pm?
    is_alert_nav_enabled = feature?(:alert_management) && any_workspace_privilege?(:view_alerts)

    alerts_path = '/a/alerts'
    ams_menu = if !itam_powered_from_d42? && (sa_enabled = feature?(:service_awareness) && any_workspace_privilege?(:view_ci))
        ams_group = [
          ['/a/services', :services, sa_enabled, :service,  t('header.tabs.services')],
          [alerts_path, :alerts, is_alert_nav_enabled, :alert,  t('header.tabs.alerts')]
        ]
        [ ams_group, t('header.tabs.it_ops'), :alert, t('header.tabs.it_ops'), 'is_group', true ]
      else
        [ alerts_path, :alerts, is_alert_nav_enabled, :alert]
    end

    ham_enabled = (current_account.features_included?(:hardware_asset_management) && itam_powered_from_d42? && any_workspace_privilege?(:view_ci))
    sam_enabled = (current_account.features_included?(:software_asset_management) && itam_powered_from_d42? && any_workspace_privilege?(:view_ci))
    d42_group = [
      ['/itam/core/device', :inventory, ham_enabled, :"d42-inventory", 'assets'],
      ['/itam/core/software', :software, sam_enabled, :"software", 'assets'],
      [cmdb_contract_filter_default_path(filter_name: "active"), :contracts, contracts_enabled,  :"contracts", 'assets'],
      ['/a/purchase_orders', :purchase_orders, purchase_orders_enabled, :"purchase_orders", 'assets']
    ]

    fs_group = [
       [ cmdb_items_path, (is_assets_enabled? ? :inventory : :assets), assets_enabled, :"inventory", 'assets' ],
       [ Ember::Constants::MODULE_URL_MAP[:cloud_assets], :cloud_assets, cloud_enabled, :"cloud-assets", 'assets' ],
       # [ '/a/cmdb/applications',                                   :software,                                    software_enabled,   :"ficon-software",     'assets'  ],
       ['/a/applications', :software, software_enabled, :"software", 'assets'  ],
       [ cmdb_contract_filter_default_path(filter_name: "active"), :contracts, contracts_enabled,  :"contracts", 'assets'  ],
       ['/a/purchase_orders', :purchase_orders, purchase_orders_enabled, :"purchase_orders", 'assets'  ]
    ]

    assets_group = itam_powered_from_d42? ? d42_group : fs_group

    d42_applications_group = [
      ['/itam/core/businessservice', :business_services, ham_enabled, :"business_service", 'applications'],
      ['/itam/core/applicationgroup', :application_groups, sam_enabled, :"application_groups", 'applications'],
      ['/itam/core/appcomp', :application_component, sam_enabled, :"application_component", 'applications'],
      ['/itam/core/certificate', :certificates, sam_enabled, :"certificates", 'applications'],
      ['/itam/core/service', :services, sam_enabled, :"services", 'applications']
    ]

    projects_group = [
        [ Ember::Constants::MODULE_URL_MAP[:fr_projects], :fr_projects, has_new_gen_pm, :"new-project-mgmt"],
        [ Ember::Constants::MODULE_URL_MAP[:fr_projects_tasks], :fr_projects_tasks, has_new_gen_pm, :"list-view"],
        [ Ember::Constants::MODULE_URL_MAP[:fr_projects_templates], :fr_projects_templates, has_new_gen_pm, :"project-templates"]
    ]

    reports_enabled = (current_account.access_default_reports? && (Itil::CustomReport.featured_report_modules.any? || Itil::CustomReport.add_default_ticket_reports?))
    freshvisuals_enabled = (any_workspace_privilege?(:view_itil_advanced_reports) && (current_account.access_analytics? || current_account.features_included?(:freshvisuals)))
    has_new_gen_pm_analytics = current_account.fr_pm_enabled? && any_workspace_privilege?(:view_manage_project_task_reports) && (current_account.access_analytics? || current_account.features_included?(:freshvisuals))
    is_mi_pir_list_enabled = if feature?(:major_incident) && (mi_workspaces = Account.current.major_incident_enabled_workspaces).length > 0
      if Workspace.multi_workspace_mode?
        mi_workspaces.any? do |workspace|
          current_user && current_user.helpdesk_agent? && current_user.privilege?(:manage_tickets, options: { workspace_id: workspace.display_id })
        end
      else
        # In single workspace mode for non-ember and global modules, global workspace will be returned as the current workspace.
        # We have to pass the primary workspace for privilege check. Otherwise, the privilege check will happen for the Global workspace and return false.
        current_user && current_user.helpdesk_agent? && current_user.privilege?(:manage_tickets, options: { workspace_id: Workspace.primary_workspace_display_id })
      end
    else
      false
    end

    is_documents_list_enabled = Account.current.esm_doc_list_view? && any_workspace_privilege?(:manage_tickets) && (any_workspace_privilege?(:view_requested_document) || any_workspace_privilege?(:view_requested_document_restricted))

    unified_analytics_enabled = current_account.er_unified_analytics?

    if unified_analytics_enabled
      ua = unified_analytics_nav_config(
        freshvisuals_enabled: freshvisuals_enabled,
        has_new_gen_pm_analytics: has_new_gen_pm_analytics,
        reports_enabled: reports_enabled,
        is_mi_pir_list_enabled: is_mi_pir_list_enabled,
        is_documents_list_enabled: is_documents_list_enabled
      )
      is_reports_menu_nested = ua[:is_reports_menu_nested]
      any_reports_item_visible = ua[:any_reports_item_visible]
      has_freddy_in_unified = ua[:has_freddy_in_unified]
      unified_analytics_url = ua[:url]
      unified_analytics_tab = ua[:tab]
      unified_analytics_icon = ua[:icon]
    else
      # check if at least two items are present in group
      is_reports_menu_nested = (reports_enabled && (freshvisuals_enabled || has_new_gen_pm_analytics) || (freshvisuals_enabled && has_new_gen_pm_analytics)) || is_mi_pir_list_enabled
    end

    analytics_row_icon = if unified_analytics_enabled
                           unified_analytics_icon
                         elsif is_reports_menu_nested
                           :"analytics-reports"
                         else
                           :"reporting"
    end

    reports_group = [
      [ unified_analytics_enabled ? unified_analytics_url : analytics_path,
        unified_analytics_enabled ? unified_analytics_tab : :new_analytics,
        freshvisuals_enabled,
        analytics_row_icon,
        'reports'],
      [ project_management_analytics_path, :fr_projects_analytics,  has_new_gen_pm_analytics, is_reports_menu_nested ? :"new-project-mgmt" : :"reporting", 'reports' ],
      [ itil_reports_path,                :standard_reports,  reports_enabled,     :"standard-reports",    'reports' ],
      [ '/a/post-incident-reports', :post_incident_report, is_mi_pir_list_enabled, is_reports_menu_nested ? :"post-incident-report" : :"reporting", 'reports'],
      [ '/b/documents', :documents, is_documents_list_enabled, :"documents", 'documents' ]
    ]

    is_dashboard_menu_nested = privilege?(:helpdesk_actions) && current_account.multi_account_msp_enabled?
    dashboard_name = is_dashboard_menu_nested ? :this_helpdesk : :dashboard
    dashboard_group = [
       [ dashboard_path,  dashboard_name ,       privilege?(:helpdesk_actions),                       :"dashboard" ],
       [ msp_dashboard_index_path,           :all_helpdesks,   is_dashboard_menu_nested,   :"msp-dashboard" ]
    ]
    is_ticket_menu_nested = any_workspace_privilege?(:manage_tickets)
    tkts_path = '/a/tickets'
    kanban_board_path = "/a/tickets/board"
    tkts_icon = is_ticket_menu_nested ? :"list-view" : :"tickets"
    problems_path = Ember::PathConstants::PROBLEMS_LIST_PATH
    changes_path = Ember::PathConstants::CHANGES_LIST_PATH
    releases_path = Ember::PathConstants::RELEASES_LIST_PATH

    tickets_group = [
      [ tkts_path,          :"tickets",     any_workspace_privilege?(:manage_tickets),                                  tkts_icon  ],
      [ kanban_board_path,  :board,         any_workspace_privilege?(:manage_tickets), :"kanban-board"  ]
    ]

    onboarding_initiator = current_user&.onboarding_user?
    offboarding_initiator = current_user&.offboarding_user?

    has_onboard_feature = current_account.features_included?(:employee_onboarding)
    has_journeys_feature = current_account.journeys_enabled?

    show_onboarding_request_list = has_onboard_feature && (any_workspace_privilege?(:view_all_onboarding_requests) || onboarding_initiator)
    show_offboarding_request_list = current_account.features_included?(:offboarding) && (any_workspace_privilege?(:view_all_offboarding_requests) || offboarding_initiator)
    show_journey_request_list = has_journeys_feature && any_workspace_privilege?(:view_journey_requests)
    show_journey_activity_list = has_journeys_feature && current_account.esm_jnys_activity_list? && any_workspace_privilege?(:view_journey_requests)

    onboarding_path_params = [ '/a/employees/onboarding-requests',   :onboarding_requests,     show_onboarding_request_list,  "onboarding"  ]
    offboarding_path_params = [ '/a/employees/offboarding-requests',  :offboarding_requests,    show_offboarding_request_list, "offboarding"  ]
    journeys_path_params = [ '/a/journeys/requests',               :journey_requests,        show_journey_request_list,     "journey-requests" ]
    journey_activities_path_params = [ '/a/journeys/activities',               :journey_activities,        show_journey_activity_list,     "journey-activities" ]

    # exisiting employee module. This part can be removed when onboarding feature is depricated.
    is_employees_menu_nested = show_onboarding_request_list || show_offboarding_request_list || show_journey_request_list || show_journey_activity_list
    employees_menu = [
      [onboarding_path_params, offboarding_path_params, journeys_path_params, journey_activities_path_params], I18n.t('header.tabs.employee_journeys'), :"employees", :"employees", 'is_group', is_employees_menu_nested
    ]

    # show nested menu only if user has access to more then one module.
    # If user has access to only one module, direct link is shown in the left nav with journeys icon.
    is_journeys_menu_nested = [show_offboarding_request_list, show_journey_request_list, show_journey_activity_list].count(true) >= 2
    journeys_menu =
      if is_journeys_menu_nested
        [
          [journeys_path_params, journey_activities_path_params, offboarding_path_params], I18n.t('header.tabs.journeys'), :"journeys", :"journeys", 'is_group', is_journeys_menu_nested
        ]
      elsif show_journey_request_list
        journeys_path_params.dup.tap { |arr| arr[3] = "journeys" }  # tapping the array to set 'journeys' as class name (also used as icon name)
      elsif show_offboarding_request_list
        offboarding_path_params.dup.tap { |arr| arr[3] = "journeys" }
      elsif show_journey_activity_list
        journey_activities_path_params.dup.tap { |arr| arr[3] = "journeys" }
      end

    admin_home_privilege = current_user&.user_workspaces(:view_admin).present?
    workload_path = "/a/workload"
    task_path = "/a/tasks"
    time_sheet_module_privilege = privilege?(:view_time_entries) && current_account.advanced_time_tracking?
    timesheet_path = '/b/time-sheets'
    admin_setting_privilege = privilege?(:manage_tickets)
    clients_path = Ember::Constants::MODULE_URL_MAP[:clients]

    mapper = [
      [ freddy_path,                        :freddy,                                      !unified_analytics_enabled && current_account.can_show_insights?,   :"freddy"   ],
    ]
    mapper << unified_analytics_reports_group_entry(reports_group, has_freddy_in_unified, is_reports_menu_nested) if unified_analytics_enabled && any_reports_item_visible
    mapper += [
      [ dashboard_group,                    I18n.t('header.tabs.dashboard'),              :"dashboard",                                             dashboard_name,               'is_group',   is_dashboard_menu_nested ],
      [ clients_path,                       :clients,                                     WorkspaceStrategies::Helpers::Workspace.fetch('show_client_icon?'),         :"clients"  ],
      [ tickets_group,                      I18n.t('header.tabs.tickets'),                :"tickets",                                               :"tickets",                   'is_group',   is_ticket_menu_nested ],
      has_onboard_feature ? employees_menu : journeys_menu,
      [ problems_path,                      :problems,                                    (feature?(:itil_modules) && any_workspace_privilege?(:view_problems)),   :"problems"   ],
      [ changes_path,                       :changes,                                     (feature?(:itil_modules) && any_workspace_privilege?(:view_changes)),    :"changes"    ],
      [ releases_path,                      :releases,                                    (feature?(:itil_modules) && any_workspace_privilege?(:view_releases)),   :"release"    ],
      [task_path,                           :tasks,                                        show_ember_task_dashboard? && show_task_dashboard?,                                             :"task"       ],
      [ timesheet_path,                     :timesheets,                                   time_sheet_module_privilege,                              :"timesheets"  ],
      ams_menu,
      [ d42_applications_group,             t('header.tabs.applications'),                     :'applications',                                          :'applications',             'is_group',  (sam_enabled || ham_enabled) ],
      [ assets_group,                       itam_powered_from_d42? ? I18n.t('header.tabs.d42_itam') : t(ci_type_to_asset_type('header.tabs.cmdb')), :'assets',                                           :assets,                 'is_group',  is_asset_menu_nested   ],
      [ ai_agents_path,                       :ai_agents,                                       show_ai_agents?,                                      :"ai-agents"    ],
      [ projects_path,                      :projects,                                        (!has_new_gen_pm && feature?(:project) && any_workspace_privilege?(:view_projects)) ,       :"project-mgmt"],
      [ projects_group,                     t('header.tabs.fr_projects'),                     :"project-mgmt",                                     t('header.tabs.fr_projects'),    'is_group', has_new_gen_pm],
      [ workload_path,                      :workload,                                        can_view_workloads? && current_user.manage_members_workload?,                                       :"workload" ],
      solutions_menu,
    ]
    mapper << [ reports_group, t('header.tabs.reports'), :'reporting', :reports, 'is_group', is_reports_menu_nested ] unless unified_analytics_enabled
    mapper << [ settings_admin_home_index_path,     :settings,                                        (admin_setting_privilege && !admin_home_privilege && !current_user.requester_with_pm_access?), :"settings"    ]

    mapper << [ resource_locator('admin_home_index', :index), :admin, admin_home_privilege, :"settings"] if admin_home_privilege
    mapper
  end

  def new_nav_menu_items
    @new_nav_menu_items ||= get_new_features('nav_menu_items')
  end

  def itil_tab(title, url, cls = false, tab_name="", cls_name="", tooltip = true)

    # In Multi Account MSP mode we are changing only the name of the dashboard to :this_helpdesk (refer title)
    # and content_tag requires "data-tab-name" to be :dashboard in order to preserve the existing behaviour.
    tab_name = :dashboard if tab_name.eql?(:this_helpdesk)

    options = {
        :"data-pjax" => "#body-container",
        :"data-keybinding" => shortcut("app_nav.#{strip_tags(title).downcase.html_safe}"),
        "class" => "menu-tab #{cls_name.to_s} ellipsis #{add_new_tag_class(tab_name.to_s, new_nav_menu_items)}" + (tooltip ? "tooltip" : ""),
        :"title" => title,
        "aria-label" => title,
    }
    if User.current.try(:agent?)
      if tab_name.eql?(:tickets)
        title = t("header.tabs.list")
        options.merge!({:"title" => title, "aria-label" => title})
      end

      ember_page_transition_builder(tab_name, options)
      react_page_transition_builder(tab_name, options)
      vue_page_transition_builder(tab_name, options) if itam_powered_from_d42?

      if tab_name.eql?(:all_helpdesks)
        options.merge!({:"target" => "_blank"})
        options.delete(:"data-pjax")
      end
      options.merge!({
        "role" => "menuitem",
        "aria-haspopup" => "false",
        "tabindex" => "0"})
    elsif User.current.try(:requester_with_pm_access?)
      ember_page_transition_builder(tab_name, options)
    end

    # TODO [CLEANUP_CLASSIC_UI]: Remove below block and remove freddy.svg file and rename freddy-dew.svg to freddy.svg
    # :nocov:
    cls_name = 'freddy-dew' if cls_name.eql?(:freddy) && dew_freddy_icon_enabled?
    # :nocov:

    icon_with_name = inline_svg_tag("nav-icons/#{cls_name.to_s}.svg") + content_tag('span', title, class: "sub").html_safe
    content_tag('li', link_to( icon_with_name , url, options), "class" => ( cls ? "active" : "" ), "data-tab-name" => tab_name, "role" => "none")
  end

  def ember_page_transition_builder(tab_name, options)
    # Need to add the ember route path in the "Ember::Constants::ROUTES" constants.
    # This will gives you the page transation with out reloading the page with ember instance.
    return if Ember::Constants::ROUTES[tab_name].blank?
    ember_data_attribute_builder(tab_name, options)
  end

  def react_page_transition_builder(tab_name, options)
    return if React::Constants::ROUTES[tab_name].blank?
    react_data_attribute_builder(tab_name, options)
  end

  def vue_page_transition_builder(tab_name, options)
    return if Vue::Constants::ROUTES[tab_name].blank?
    vue_data_attribute_builder(tab_name, options)
  end

  def ember_data_attribute_builder(tab_name, options)
    options[:"data-ember-transition"] = Ember::Constants::ROUTES[tab_name].to_json
    options[:"data-pjax"] = "#ember-body-content"
  end

  def react_data_attribute_builder(tab_name, options)
    options[:"data-modern-transition"] = React::Constants::ROUTES[tab_name].to_json
    options[:"data-pjax"] = "#react-body-content"
  end

  def vue_data_attribute_builder(tab_name, options)
    options.delete(:"data-ember-transition")
    options[:"data-modern-transition"] = Vue::Constants::ROUTES[tab_name].to_json
    options[:"data-pjax"] = "#vue-body-content"
  end

  def namespace_application
    current_user && :helpdesk
  end

  def edit_privilege?(item)
    if item.is_a?(Helpdesk::Ticket)
      return privilege?(:edit_ticket_properties, item)
    else
      val = item.is_a?(String) ? item : demodulize_item(item).pluralize
      actual_item = item.is_a?(String) ? nil : item
      return (privilege?("edit_#{val}".to_sym, actual_item) || manage_privilege_old?(item))
    end
  end

  def verify_itil_tasks_permission?(item)
    mod = item.class.to_s.demodulize.downcase
    if mod.in?(%w(change problem release))
      privilege?("manage_#{mod}_tasks".to_sym)
    else
      edit_privilege?(item)
    end
  end

  def any_workspace_privilege?(privilege)
    current_user&.user_workspaces(privilege).present?
  end

  def get_account_attributes
    if current_user && current_user.helpdesk_agent?
       {
        account_id: current_account.id,
        name: current_user.name,
        account_name: current_account.name,
        organisation_domain: current_account.organisation_domain,
        account_type: current_account.subscription_from_cache.state,
        created_date: current_account.created_at,
        email: current_user.email,
        plan_name: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[current_account.subscription_from_cache.subscription_plan_id],
        last_login_time: current_user.last_login_at,
        is_agent: current_user.agent?,
        mode: current_account.mode,
        cloud_type: current_account.cloud_type,
        support: {
          email: Freshservice::Support.email,
          url: Freshservice::Support.url,
          name: Freshservice::Support.support_name
        }
      }.to_json
    else
      {
        account_id: current_account.id,
        support: {
          email: Freshservice::Support.email,
          url: Freshservice::Support.url,
          name: Freshservice::Support.support_name
        }
      }.to_json
    end
  end

  def create_privilege?(item)
    val = item.is_a?(String) ? item : demodulize_item(item).pluralize
    privilege?("create_#{val}".to_sym) || manage_privilege_old?(item)
  end

  def manage_privilege?(item)
    create_privilege?(item) || edit_privilege?(item) || manage_privilege_old?(item)
  end

  def manage_privilege_old?(item) #Need to remove
    val = item.is_a?(String) ? item : demodulize_item(item).pluralize
    actual_item = item.is_a?(String) ? nil : item
    Rails.logger.info("manage_privilege_old? method being called for #{val}")
    privilege?("manage_#{val}".to_sym, actual_item)
  end

  def required_star(translation, add_class = nil)
    required_star_class = "required_star"
    required_star_class += " #{add_class}" unless add_class.nil?
    (translation + content_tag(:sup, "*", class: required_star_class)).html_safe
  end

  def ci_path(args_hash)
    args_hash['name']
  end

  # This represent the old msp and the newer msp is configured by account mode
  def msp_enabled?
    defined?(@is_msp) ? @is_msp : @is_msp = current_account.features_included?(:msp_plugin)
  end

  def ams_enabled_workspaces
    return [] unless current_account.features_included?(:alert_management)

    Workspace.ams_enabled_workspaces.map { |ws| ws[:display_id] }
  end

  def view_cmdb?
    current_account.ham_enabled? && privilege?(:view_ci)
  end

  def render_crm_apps_in_requester_page
    output = ""
    CRM_APPS.each do |crm_app|
      if is_application_installed?(Integrations::Constants::APP_NAMES[crm_app])
        output << %(<div id="contact_info_#{crm_app}" class='requester_tab'>)
        @liquid_objects = {"requester" => @user}
        widget_code = get_app_widget_script(Integrations::Constants::APP_NAMES[crm_app], "#{crm_app}_widget", @liquid_objects)
        output << %(<textarea class="hide"><div id="#{crm_app}">)
        output << Liquid::Template.parse(widget_code).render
        output << %(</div></textarea></div>)
      end
    end
    output.html_safe
  end

  def notification_content
    user_approvals = current_account.approvals.all_approvals(current_user.id).requested_approvals.includes([{:user => :avatar}, :approvable, :member]).order(updated_at: :desc)
    output = %(<div class="pos-rel notification-content"><i class='ficon-notifications'></i>)
    output << content_tag(:div, h(user_approvals.size), :class => "notify-circle") unless user_approvals.blank?
    output << %(<div class="notification-popup w400 hide">)
    output << content_tag(:div, t("portal.notifications"), :class => "notify-header")
    output << notification_wrapper(user_approvals)
    output << %(</div></div>)
    output
  end

  def notification_wrapper(user_approvals)
    output = %(<div class="notification-wrapper">)
    user_approvals.each do |approval|
      output << %(<div class="notify-items clearfix">)
      if approval.member_id == current_user.id
        output << content_tag(:div, user_avatar(approval.user), :class => "pull-left requester-img")
      else
        output << content_tag(:div, user_avatar(approval.member), :class => "pull-left requester-img")
      end
      output << %(<div class="pull-left notify-content"><div>)
      if approval.member_id == current_user.id
        output << t('portal.requested_approval_for', :requester_name => approval.user.name).html_safe
      else
        output << t('portal.delegated_requested_approval', :delegator_name => approval.member.name).html_safe
      end
      output << "&nbsp;"
      is_delegatee = (current_user.id == approval.delegatee_id) ? true : false
      token = approval.generate_jwt_token(is_delegatee)
      output << link_to(approval.approvable.human_display_id, "#{public_approval_url(:id => 'token', :host => current_account.host)}?value=#{token}", :target => "_blank")
      output << "&nbsp;<div class='since'>#{time_ago_in_words(approval.updated_at)}</div>"
      output << %(</div><div></div></div></div>)
    end
    output << content_tag(:div, (content_tag(:div, t('portal.no_new_notifications'), :class=>"no-row")), :class => "notify-items") if user_approvals.blank?
    output << %(</div>)
  end

  def msp_content_change(content, ele = {})
    msp_enabled? ? I18n.t("#{content}_msp", **ele) : CustomTranslate.by_strategy(content, **ele)
  end

  def get_user_credentials(installed_app, user_id)
    installed_app.user_credentials.find_by(user_id: user_id).try(:auth_info)
  end

  def cssurvey_path(args_hash)
    comment_path(args_hash, t('activities.cssurvey'))
  end

  def agents_list(light_agents = false)
    records = current_account.agents_from_cache
    records
  end

  def department_search_enabled?
    current_account.department_search_enabled?
  end

  def description_attachment params = {}#need to be verified
    render :partial => "helpdesk/tickets/description_attachment", :locals => {:filename => params[:filename], :value => params[:value], :name => params[:name], :size => params[:size]}
  end

  def appcues_people_tracing
    attributes = {
      userId: current_user.id,
      name: current_user.name,
      accountMode: current_account.mode,
      plan: Subscription.fetch_by_account_id(current_account.id).subscription_plan.name,
      roles: current_user.get_user_roles,
      pod: PodConfig['CURRENT_POD'],
      isrecommendedlauncher: current_account.id % 2 == 0 && show_recommended_for_you?,
      iswscreator: current_user.preferences[:workspace]&.key?(:isNewWSPopupShown)
    }
    attributes.merge!(isCopilotEnabled: current_account.copilot_enabled_users.include?(current_user.id), userLanguage: current_user.language) if current_account.subscription_from_cache.active?
    attributes
  end

# This code will be uncommented while we add on boarding manual using inline manuals
  def inline_manual_people_tracing
    inline_manual_attributes = {
      uid: current_user.id,
      # :email    => current_user.email,
      # :username => current_account.full_domain,
      name: current_user.name,
      # :created  => current_account.created_at.to_i,
      # :updated  => current_user.last_login_at.to_i,
      plan: Subscription.fetch_by_account_id(current_account.id).subscription_plan.name,
      roles: current_user.get_user_roles,
      pod: PodConfig['CURRENT_POD'],
      isrecommendedlauncher: current_account.id % 2 == 0 && show_recommended_for_you?
    }
    inline_manual_attributes.merge!({
      iswscreator: current_user.preferences[:workspace]&.key?(:isNewWSPopupShown)
    })
    inline_manual_attributes
  end

  def inline_manual_dynamic_options
    inline_manual_options = {
      variables: {
        'tickets': current_account.tickets.use_index(:primary).first&.display_id,
        'changes': current_account.itil_changes.first&.display_id,
        'automators': current_account.workflows&.first&.id
      }
    }
    inline_manual_options
  end

# This code will be uncommented while we add on boarding manual using inline manuals
  # def inlinemanual_topic_id
  #   topic = (current_user.privilege?(:admin_tasks)) ? 'admin_topic' : 'agent_topic'
  #   User::INLINE_MANUAL[topic]
  # end

  def inm_tour_button(text,topic_id)
      link_to(text, '#', :rel => 'guided-inlinemanual', "data-topic-id" => topic_id, :class=> 'inm_tour_button')
  end

  def fetch_department_by_ids dep_ids
    selected_deps = current_account.departments.where({ :id => dep_ids }) unless dep_ids.blank?
    return selected_deps || []
  end

  def get_label_in_portal field
    field.translated_label_in_portal
  end

  def ticket_field_label(field)
    return CustomTranslate.label(field.label) unless field.is_default_field?
    field.get_label_name(field)
  end

  def check_for_project_priv(module_array)
    return unless current_account.fs_or_fr_project_enabled?
    icon_name = current_account.fr_pm_enabled? ? 'new_project_mgmt' : 'projects'
    if current_user.privilege?(:view_projects)
      module_array.push([:view_projects, 'projects', icon_name])
    elsif current_user.privilege?(:manage_all_projects)
      module_array.push([:manage_all_projects, 'projects', icon_name])
    end
  end

  def check_for_project_tasks_priv(module_array)
    return unless current_account.fr_pm_enabled?
    if current_user.privilege?(:view_projects)
      privilege = :view_projects
    elsif current_user.privilege?(:manage_all_projects)
      privilege = :manage_all_projects
    end
    module_array.push([privilege, 'project_issues', 'list_view', 'project_tasks'])
  end

  def construct_module_search
    search_modules = []
    module_array = [[:manage_tickets, 'tickets']]
    if current_account.features_included?(:itil_modules)
      module_array.push([:view_problems, 'problems'], [:view_changes, 'changes'], [:view_releases, 'releases', 'release'] )
    end
    module_array.push([:view_ci, 'config_items', 'inventory', 'inventory']) if current_account.ham_enabled?
    module_array.push([:view_contracts, 'contracts']) if current_account.features_included?(:contract)
    module_array.push([:view_purchase_orders, 'purchase_orders']) if current_account.features_included?(:purchase_order)
    check_for_project_priv(module_array)
    check_for_project_tasks_priv(module_array)
    module_array.push([:view_solutions, 'solutions'], [:view_contacts, 'requesters', 'requester_new'], [:view_agents, 'agents', 'agent_new'], [:view_department, 'departments', 'company_building_new'])
    module_array.each do |mod_arr|
      add_to_mod_hash(search_modules, mod_arr)
    end
    search_modules
  end

  def is_valid_url?(url_value)
    !!(url_value =~ /^(?:(?:(?:https?|ftp):)?\/\/)(?:\S+(?::\S*)?@)?(?:(?!(?:10|127)(?:\.\d{1,3}){3})(?!(?:169\.254|192\.168)(?:\.\d{1,3}){2})(?!172\.(?:1[6-9]|2\d|3[0-1])(?:\.\d{1,3}){2})(?:[1-9]\d?|1\d\d|2[01]\d|22[0-3])(?:\.(?:1?\d{1,2}|2[0-4]\d|25[0-5])){2}(?:\.(?:[1-9]\d?|1\d\d|2[0-4]\d|25[0-4]))|(?:(?:[a-z\u00a1-\uffff0-9]-*)*[a-z\u00a1-\uffff0-9]+)(?:\.(?:[a-z\u00a1-\uffff0-9]-*)*[a-z\u00a1-\uffff0-9]+)*(?:\.(?:[a-z\u00a1-\uffff]{2,})).?)(?::\d{2,5})?(?:[\/?#]\S*)?$/i)
  end

  def is_trial_account?
    cookies[HashedData::STATE].eql?(HashedData::STATES['trial'])
  end

  def current_region_for_omnibar
    CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']]
  end

  def current_account_org_domain
    Account.current.organisation_domain
  end

  def current_account_domain
    if Rails.env.development? || Rails.env.test?
      protocol = 'http://'
      port = ":#{request.port}"
    else
      protocol = 'https://'
      port = ''
    end
    protocol + current_account&.full_domain + port
  end

  def can_show_associations?
    current_account.id < AppConfig['association_pills_account_limit']
  end

  def check_force_authenticated_redis_key?(item)
    val = current_user&.check_force_authn_redis_key(session.id)
    expected_val = "#{Itil::Approval::APPROVALS_PATH_BY_CLASS[item.class.name]}#{item.display_id}"
    val == expected_val
  end

  def get_translated_role_attributes(role)
    return role unless role.default?

    role_obj = {}
    default_role_label = role.name.parameterize.underscore
    role_obj[:name] = t("roles.default_roles.#{default_role_label}")
    role_obj[:description] = t("roles.default_roles.#{default_role_label + '_description'}")
    role_obj
  end

  def ember_page?
    !!@is_ember_page
  end

  def react_page?
    !!@is_react_page
  end

  def should_module_preload_react_entry?
    react_page? || kbase_modern_rte_enabled_page? || current_account&.emb_lnb_customisation?
  end

  def vue_page?
    !!@is_vue_page
  end

  def modern_page?
    ember_page? || react_page? || vue_page?
  end

  def legacy_page?
    !modern_page?
  end

  # :nocov:
  def load_updated_jquery_plugins?
    current_user && current_user.agent?
  rescue
    false
  end
  # :nocov:

  def can_access_workspace
    is_play_god_in_single_ws = current_user.privilege?(:admin_tasks, nil, options: {account_level_access: true} ) && Workspace.single_workspace_mode
    has_multiple_ws_mode_with_gs = !Workspace.single_workspace_mode && global_settings_visible?
    has_user_as_admin_multiple_ws = current_user.privilege?(:view_admin) && (current_user.user_workspaces_exclude_global(:view_admin).count > 1)
    is_play_god_in_single_ws || has_user_as_admin_multiple_ws || has_multiple_ws_mode_with_gs
  end

  def can_load_workspace_switcher
    return false unless current_user
    is_msp_enabled = current_account.msp_enabled? || current_account.multi_account_msp_enabled?
    !is_msp_enabled && can_access_workspace
  end

  def global_settings_visible?
    has_any_ws_elevated_permission_present = (current_user.privileged_workspace_from_cache.keys & Helpdesk::Roles::WORKSPACE_SCOPE_ACCOUNT_LEVEL_ELEVATED_PERMISSION).present?
    if current_user.business_team_addon_agent?
      has_any_ws_elevated_permission_present
    else
      current_user.privilege?(:view_admin, nil, options: {account_level_access: true}) || current_user.privilege?(:admin_tasks) || has_any_ws_elevated_permission_present
    end
  end

  def customize_portal_title(portal)
    return t("admin.products.product.customize_portal") unless current_account.try_portal_designer_erm?
    portal.portal_designer? ? t("admin.products.product.customize_portal") : t('admin.helpdesk_rebranding.existing_customizer')
  end

  def active_portal
    current_portal || current_account.main_portal_from_cache
  end

  def customize_portal_path(portal)
    portal.portal_designer? ? "/a/portals/#{portal.id}/customise/" : admin_portal_template_path(portal)
  end

  def try_portal_designer_title(portal)
    portal.try_it_out? ? I18n.t('admin.helpdesk_rebranding.continue_customizing') : I18n.t('admin.helpdesk_rebranding.try_portal_designer')
  end

  def portal_published_date(portal)
    portal_customization_for(portal).published_date || portal.updated_at
  end

  def portal_draft_published_date(portal)
    portal_customization_for(portal).try(:current_version).try(:updated_at) || portal.updated_at
  end

  def portal_published_by(portal)
    portal_customization_for(portal).try(:published_by).try(:name)
  end

  def rebranding_page_title
    rebrand_title = Account.current.mee_multiple_portals_erm? ? I18n.t('admin.home.index.helpdesk_settings') : I18n.t('admin.home.index.rebranding')
    current_account.try_portal_designer_erm? ? I18n.t('admin.helpdesk_rebranding.helpdesk_settings.title') : rebrand_title
  end

  def rebranding_page
    current_account.mee_multiple_portals_erm? ? url_generator('/a/admin/portals') : portals_back_url
  end
  def portals_back_url
    current_account.try_portal_designer_erm? ? '/admin/helpdesk-rebranding' : '/account/edit'
  end
  def construct_all_ws_options_tag(workspaces)
    options = "<option data-id=\"#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}\" value=\"#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}\" data-logo-url=\"#{AssetHelper.cdn_url('workspace/all-workspaces.svg')}\" data-logo-present=\"true\" data-logo-id=\"\">" + "#{escape_javascript(I18n.t('js_translations.workspace.all_workspaces'))}" + "</option>"
    other_ws_options = construct_ws_options_tag(workspaces)
    options = "#{options}#{other_ws_options}"
    options
  end

  def construct_ws_options_tag(workspaces)
    workspaces.each_with_object("") do |workspace, tag|
      tag <<
        "<option data-id=\"#{workspace.display_id}\" value=#{workspace.display_id} data-logo-url=\"#{workspace.logo_url}\" data-logo-present=\"#{workspace.workspace_logo.present?}\" data-logo-id=\"#{workspace.logo_id}\">" +
          "#{escape_javascript(CGI.unescapeHTML(workspace.name))}" +
        "</option>"
    end
  end

  def new_admin_ux_changes?
    true
  end

  def personalized_onboarding_enabled?
    @personalized_onboarding_enabled ||= current_account.subscription.trial? && current_account.personalized_onboarding? && current_user&.email == current_account.admin_email && !current_account.cloned_account?
  end

  def admin_trial_user?
    @admin_trial_user ||= current_account.subscription_from_cache.trial? && current_user&.email == current_account.admin_email && !current_account.cloned_account?
  end

  def can_invite_agents?
    !current_account.cloned_account? && !current_account.is_sandbox_account? && current_account.subscription_from_cache.trial? && current_user&.privilege?(:manage_agents)
  end

  def user_pilot_company_attributes_sent?
    BaseRedis.get_key(Redis::RedisKeys::USER_PILOT_COMPANY_ATTRIBUTES % { account_id: current_account.id }).present?
  end

  def set_user_pilot_company_attributes_sent
    BaseRedis.set_key_and_expiry(Redis::RedisKeys::USER_PILOT_COMPANY_ATTRIBUTES % { account_id: current_account.id }, true, 1.day.to_i)
  end

  def ask_geo_limitation_consent
    current_account.ai_copilot_sts_geo_slider? && current_account.freddy_copilot_addon? && current_user.privilege?(:admin_tasks) && FreddyConfigs.similar_incident_suggester_enabled? && !FreddyConfigs.geo_limitation_consent? && !FreddyConfigs.sts_onboarded?
  end

  private

  # Computes all derived values needed to render the unified analytics nav entry
  # (er_unified_analytics flag ON path only). Accepts the already-resolved report
  # visibility booleans so the method stays side-effect-free and easy to test.
  def unified_analytics_nav_config(freshvisuals_enabled:, has_new_gen_pm_analytics:,
                                   reports_enabled:, is_mi_pir_list_enabled:,
                                   is_documents_list_enabled:)
    has_freddy_in_unified = current_account.can_show_insights?

    # analytics + freddy insights share a single page (/analytics/freddy-insights)
    # so they count as one item. The analytics row is gated on freshvisuals_enabled,
    # so has_freddy_in_unified alone does not produce a visible row.
    unified_item_visible = freshvisuals_enabled || has_freddy_in_unified
    nested = [unified_item_visible, has_new_gen_pm_analytics, reports_enabled,
              is_mi_pir_list_enabled, is_documents_list_enabled].count(true) >= 2
    any_visible = freshvisuals_enabled || has_new_gen_pm_analytics || reports_enabled ||
                  is_mi_pir_list_enabled || is_documents_list_enabled

    presentation = unified_analytics_nav_presentation(has_freddy_in_unified)

    # Icon used for the analytics child row in `reports_group`:
    # - When the group is nested (dropdown), the row sits inside the menu and
    #   gets the analytics-specific icon (freddy_analytics / analytics-reports).
    # - When the group renders as a single standalone item (not nested), the
    #   child row IS the visible icon. It must match the group's outer icon so
    #   the AI insights identity is preserved (freddy_analytics for the
    #   analytics + freddy single-item case, reporting otherwise). Without this
    #   the standalone item would fall back to the generic reporting icon.
    row_icon = nested ? presentation[:icon] : unified_analytics_group_icon(has_freddy_in_unified)

    {
      has_freddy_in_unified:    has_freddy_in_unified,
      is_reports_menu_nested:   nested,
      any_reports_item_visible: any_visible,
      url:                      presentation[:url],
      tab:                      presentation[:tab],
      icon:                     row_icon
    }
  end

  def unified_analytics_nav_presentation(has_freddy_in_unified)
    if has_freddy_in_unified
      { url: '/analytics/freddy-insights', tab: :ai_insights_analytics, icon: :"freddy_analytics" }
    else
      { url: analytics_path, tab: :new_analytics, icon: :"analytics-reports" }
    end
  end

  # Icon for the outer unified reports group (dropdown header when nested,
  # standalone icon when not nested). Shared by the group entry and the child
  # row so the two stay visually in sync.
  def unified_analytics_group_icon(has_freddy_in_unified)
    has_freddy_in_unified ? :'freddy_analytics' : :'reporting'
  end

  # Builds the top-level mapper entry for the unified reports group
  # (er_unified_analytics flag ON path only).
  def unified_analytics_reports_group_entry(reports_group, has_freddy_in_unified, is_reports_menu_nested)
    title = has_freddy_in_unified ? t('header.tabs.ai_insights_reporting') : t('header.tabs.reports')
    icon  = unified_analytics_group_icon(has_freddy_in_unified)
    tab   = has_freddy_in_unified ? :ai_insights_analytics : :reports
    [reports_group, title, icon, tab, 'is_group', is_reports_menu_nested]
  end

  def kbase_modern_rte_enabled_page?
    ember_page? && current_account&.emb_modern_text_editor? && solution_article_new_or_edit_path?
  end

  def solution_article_new_or_edit_path?
    SOLUTION_ARTICLE_NEW_EDIT_PATHS.any? { |checker| checker.match?(request.path) }
  end

  def disabled?(config)
    if config.key?(:disabled)
      config[:disabled]
    else
      false
    end
  end

  def determine_ticket_dom_type(field, dom_type)
    Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? 'nested_field' : dom_type
  end

  def determine_ticket_field_value(field, field_value)
    (field.field_type.eql?('default_ticket_type') && params[:ticket_type].present?) ? 'Service Request' : field_value
  end

  def build_ticket_element_class(required, dom_type, field, object_name)
    element_class = " #{ (required && !object_name.eql?(:template_data)) ? 'required' : '' } #{ (!dom_type.eql?("date")) ? dom_type : '' }"
    element_class += ' required_closure' if field.required_for_closure && !field.required
    element_class += ' section_field' if field.section_field?
    element_class
  end

  def build_ticket_field_label(field_label, required, dom_type, is_edit)
    field_label = '<span data-ellipsis="true">' + field_label + '</span>'
    field_label += '<span class="required_star">*</span>'.html_safe if required
    field_label += "#{add_requester_field}".html_safe if dom_type == 'requester' && !is_edit # add_requester_field has been type converted to string to handle false conditions
    field_label
  end

  def determine_ticket_field_name(field_name, field)
    field_name.blank? ? field.field_name.html_safe : field_name.html_safe
  end

  def build_ticket_object_name(object_name, field)
    "#{object_name.to_s}#{ (!field.is_default_field?) ? '[custom_field]' : '' }".html_safe
  end

  def build_ticket_label_tag(object_name, field, pl_value_id, field_label, field_name)
    label_tag (pl_value_id ? object_name + '_' + field.field_name + '_' + pl_value_id : object_name + '_' + field.field_name), field_label.html_safe, 'data-field-label' => field_name
  end

  def build_ticket_element_by_dom_type(dom_type, form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    send(:"build_#{dom_type}_element", form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
  end

  def build_date_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    time_field = field.date_only? ? '' : text_field(object_name, "#{field_name}_time", class: "datepair #{element_class} time_input", placeholder: 'HH:MM', value: account_date_format(field_value, 'time'), 'data-domhelper-name': "#{field_name}_time", maxlength: 10, 'data-field-name': "#{field_name}_time")
    label + content_tag(:div, content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, 'date') != '' || account_date_format(field_value, 'time') != '') ? 'active' : '')) + text_field(object_name, "#{field_name}_date", class: "datepair #{element_class} date", placeholder: placeholder_format, value: account_date_format(field_value, 'date'), 'data-domhelper-name': "#{field_name}_date", 'data-field-name': "#{field_name}_date") + time_field, class: 'date_time_box', 'data-domhelper-name': field_name)
  end

  def build_text_decimal_number_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    element_class += ' effort_format' if field.field_type.eql?('default_planned_effort')
    label + text_field(object_name, field_name, class: element_class, value: "#{field_value}", 'data-domhelper-name': field_name, "data-field-name": field_name)
  end

  # Create aliases so that decimal, number, and text dom_types all use the same method
  alias_method :build_decimal_element, :build_text_decimal_number_element
  alias_method :build_number_element, :build_text_decimal_number_element
  alias_method :build_text_element, :build_text_decimal_number_element

  def build_paragraph_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    is_mini_para = field.mini_para_field?
    element_class += ' para-mini' if is_mini_para
    element = label + text_area(object_name, field_name, class: element_class, value: field_value, 'data-domhelper-name': field_name, "data-field-name": field_name)
    element += content_tag(:div, content_tag(:span, field_value.length, class: 'current-count') + " / #{Import::CustomField::MAX_LENGTH_MINI_PARAGRAPH}", class: 'para-count') if is_mini_para
    element
  end

  def build_dropdown_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    options = {class: element_class + ' select2', "data-domhelper-name": field_name, "data-field-name": field_name}
    if %w[default_priority default_urgency default_impact default_status].include?(field.field_type)
      label + select(object_name, field_name, field.html_unescaped_choices, {selected: field_value}, options)
    elsif field.field_type == 'default_ticket_type'
      label + select(object_name, field_name, field.html_unescaped_choices(@ticket, nil, workspace: @ticket.try(:workspace)), {selected: field_value}, options)
    elsif field.field_type == 'default_source'
      other_opts = {selected: field_value}
      res = field.html_unescaped_src_choices(field_value)
      other_opts[:disabled] = field_value unless res[:active] # Disable the current ticket choice value if it is not active
      label + select(object_name, field_name, res[:choices], other_opts, options)
    else
      label + select(object_name, field_name, field.html_unescaped_choices, {include_blank: INCLUDE_BLANK, selected: field_value}, options)
    end
  end

  def build_dropdown_blank_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    return build_department_ticket_element(label, object_name, field_name, field, field_value, element_class, workspace_id, scoped_to_workspace) if department_field?(field)
    return build_lookup_element(label, field, object_name, field_name, element_class, field_value, workspace_id, scoped_to_workspace) if field.all_lookup_field?
    return build_multi_select_ticket_element(label, object_name, field_name, field, field_value, element_class) if field.multi_select_field?
    use_standard_dropdown?(field) ? build_standard_dropdown_ticket_element(label, object_name, field_name, field, field_value, element_class) : build_paginated_dropdown_ticket_element(label, object_name, field_name, field, field_value, element_class)
  end

  def department_field?(field)
    field.field_type.eql?('default_department'.freeze)
  end

  def build_lookup_element(label, field, object_name, field_name, element_class, field_value, workspace_id, scoped_to_workspace)
    label + construct_lookup_field(field, object_name, field_name, element_class, field_value, field.multi_lookup_field?, workspace_id, scoped_to_workspace)
  end

  def use_standard_dropdown?(field)
    !current_account.component_pagination? || field.field_type.eql?('default_group'.freeze) || field.field_type.eql?('default_agent'.freeze) || field.has_sections?
  end

  def build_department_ticket_element(label, object_name, field_name, field, field_value, element_class, workspace_id, scoped_to_workspace)
    department_search_enabled? ? build_searchable_department_element(label, object_name, field_name, field_value, element_class, workspace_id, scoped_to_workspace) : build_standard_department_element(label, object_name, field_name, field, field_value, element_class)
  end

  def build_searchable_department_element(label, object_name, field_name, field_value, element_class, workspace_id, scoped_to_workspace)
    department = current_account.departments.find_by(id: field_value) if field_value.present?
    element = label + render_department_scripts(object_name, field_name, department, workspace_id, scoped_to_workspace)
    element + text_field(object_name, field_name, class: element_class, value: '', "data-domhelper-name": field_name, "data-field-name": field_name)
  end

  def build_standard_department_element(label, object_name, field_name, field, field_value, element_class)
    options = build_department_select_options(field, field_value)
    label + select(object_name, field_name, field.html_unescaped_choices(@ticket), options,
                   {class: element_class + ' select2', "data-domhelper-name": field_name, "data-field-name": field_name})
  end

  def render_department_scripts(object_name, field_name, department, workspace_id, scoped_to_workspace)
    render(partial: '/itil/departments/department_scripts',
           locals: {
             department: (department || @ticket.try(:department)),
             id: "#{object_name}_#{field_name}",
             allowclear: (@ticket.new_record? ? true : false),
             workspace_id: workspace_id,
             is_scoped_to_workspace: scoped_to_workspace
           })
  end

  def build_department_select_options(field, field_value)
    options = {selected: field_value}
    should_include_blank = !(field.field_type.eql?('default_department') && department_exists_for_ticket?)
    options.update({include_blank: INCLUDE_BLANK}) if should_include_blank
    options
  end

  def department_exists_for_ticket?
    @ticket.new_record? ? false : @ticket.department
  end

  def build_multi_select_ticket_element(label, object_name, field_name, field, field_value, element_class)
    if current_account.component_pagination?
      field_type = CommonConstants::FIELD_TYPES_BY_NAME[:custom_field]
      selected_value = field_value.present? ? field_value.map { |x| x[:id] }.join(',') : ''
      options = { class: "#{element_class} select2 multiple ticket_ms_field", 'data-pagination': true, 'data-domhelper-name': field_name, value: selected_value, 'data-default-value': field_value.to_json,
                  'data-remote-url': "#{API_V2_PATH}/ticket_field_finder/fetch_choices?field_type=#{field_type}&field_id=#{field.id}&ignore_default=true", "data-field-name": field_name }
      label + text_field(object_name, field_name, options)
    else
      selected_value = field_value.present? ? field_value.map { |x| x[:id] } : []
      html_opts = { class: element_class + ' select2', "data-domhelper-name": field_name, "data-field-name": field_name, multiple: true }
      options = {selected: selected_value}
      label + select(object_name, field_name, field.html_unescaped_choices(@ticket), options, html_opts)
    end
  end

  def build_standard_dropdown_ticket_element(label, object_name, field_name, field, field_value, element_class)
    obj = @item || @ticket
    options = {selected: field_value, include_blank: INCLUDE_BLANK}
    # Disable the deactive agent choice value if it is deactive agent
    options[:disabled] = field_value if field.field_type.eql?('default_agent') && field_name.eql?('responder_id') && @ticket.responder&.deactivated_agent?
    label + select(object_name, field_name, field.html_unescaped_choices(@ticket, workspace: obj.workspace), options, {class: element_class + ' select2', "data-domhelper-name": field_name, "data-field-name": field_name})
  end

  def build_paginated_dropdown_ticket_element(label, object_name, field_name, field, field_value, element_class)
    field_type = CommonConstants::FIELD_TYPES_BY_NAME[:custom_field]
    field_value = field_value.to_s
    field_selected_value = CGI.unescapeHTML(CustomTranslate.label(field_value))
    label + text_field(object_name, field_name, class: element_class + ' select2', value: field_selected_value, 'data-pagination': true, 'data-domhelper-name': field_name, 'data-field-name': field_name, "data-default-id": field_value, "data-default-value": field_selected_value, "data-remote-url": "#{API_V2_PATH}/ticket_field_finder/fetch_choices?field_type=#{field_type}&field_id=#{field.id}")
  end

  def build_nested_field_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    label + nested_field_tag(object_name, field_name, field, {include_blank: INCLUDE_BLANK, selected: field_value, pl_value_id: pl_value_id}, {class: element_class + ' select2', 'data-domhelper-name': field_name, "data-field-name": field_name, "data-pagination": current_account.component_pagination?}, field_value, in_portal, required)
  end

  def build_hidden_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    hidden_field(object_name, field_name, value: field_value)
  end

  def build_content_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    CGI.unescapeHTML(field.field_options['content_details'])
  end

  def build_checkbox_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    check_box_html = {class: element_class, 'data-domhelper-name': field_name, "data-field-name": field_name}
    if pl_value_id
      id = gsub_id object_name + '_' + field_name + '_' + pl_value_id
      check_box_html[:id] = id
    end
    checkbox_element = if required
                         check_box_tag(%{#{object_name}[#{field_name}]}, 1, field_value.present?, check_box_html)
                       else
                         check_box_html[:checked] = field_value
                         check_box(object_name, field_name, check_box_html)
    end
    content_tag(:div, (checkbox_element + label).html_safe, class: 'checkbox-group')
  end

  def build_html_paragraph_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    (params[:format] == 'widget') ? build_widget_html_element(form_builder, label, field_name, field_value, element_class, required) : build_standard_html_element(form_builder, label, object_name, field_name, field, field_value, element_class, required)
  end

  def build_widget_html_element(form_builder, label, field_name, field_value, element_class, required)
    element_class += ' required_redactor' if required
    form_builder.fields_for(:ticket_body, @ticket.ticket_body) do |builder|
      label + builder.text_area(field_name, class: element_class, value: field_value, "data-wrap-font-family": true)
    end
  end

  def build_standard_html_element(form_builder, label, object_name, field_name, field, field_value, element_class, required)
    element_class = prepare_html_element_class(element_class, required, object_name, field)
    editor_type = determine_editor_type(object_name)
    id, name = build_html_element_attributes(object_name)
    redactor_wrapper = build_redactor_textarea(form_builder, field_name, element_class, field_value, editor_type, id, name)
    redactor_wrapper += build_editor_insert_buttons(field) if field.field_type == 'default_description'
    label + content_tag(:div, redactor_wrapper, class: 'redactor_wrapper')
  end

  def prepare_html_element_class(element_class, required, object_name, field)
    element_class += ' required_redactor' if required && !object_name.eql?(:template_data.to_s)
    element_class += ' ta_insert_cr' if field.field_type == 'default_description'
    element_class
  end

  def determine_editor_type(object_name)
    object_name.eql?('template_data') ? :template : :ticket
  end

  def build_html_element_attributes(object_name)
    id = "#{object_name}_ticket_body_attributes_description_html"
    name = "#{object_name}[ticket_body_attributes][description_html]"
    [id, name]
  end

  def build_redactor_textarea(form_builder, field_name, element_class, field_value, editor_type, id, name)
    redactor_wrapper = ''
    form_builder.fields_for(:ticket_body, @ticket.ticket_body) do |builder|
      redactor_wrapper = builder.text_area(field_name, class: element_class, value: field_value, "data-wrap-font-family": true, "editor-type": editor_type, id: id, name: name)
    end
    redactor_wrapper
  end

  def build_editor_insert_buttons(field)
    content_tag(:div, render(partial: 'helpdesk/tickets/show/editor_insert_buttons',
                             locals: {cntid: 'tkt-cr'}), class: 'request_panel')
  end

  def build_requester_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    element = content_tag(:div, label + content_tag(:div, render(partial: '/shared/autocomplete_email', formats: [:html],
                                                                 locals: {object_name: object_name, field: field, url: search_autocomplete_requesters_path, department_search: department_search_enabled?, placeholder: ''})), class: 'requester-email clearfix')
    element += hidden_field(object_name, :requester_id, value: @item.requester_id)
    element += label_tag('', "#{add_requester_field}".html_safe, class: 'hidden') if is_edit
    element = add_cc_field_tag element, field unless is_edit or params[:format] == 'widget'
    element
  end

  def build_email_element(form_builder, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id, in_portal, required, scoped_to_workspace)
    element = label + text_field(object_name, field_name, class: element_class, value: field_value)
    element = add_cc_field_tag element, field if field.portal_cc_field? && !is_edit && controller_name.singularize != 'feedback_widget'
    element += add_name_field if !is_edit and !current_user
    element
  end

  def build_ticket_final_container(element, dom_type, field, field_name, field_value)
    fd_class = build_field_class(dom_type, field, field_name)
    options = build_field_options(fd_class, field, field_name, field_value)
    content_tag :li, element.html_safe, options
  end

  def build_field_class(dom_type, field, field_name)
    fd_class = "#{ dom_type } #{ field.field_type } field"
    fd_class += build_conditional_classes(field, field_name, fd_class)
    fd_class << ' dynamic_lookup' if field.all_lookup_field? && field.data_source != LookupFields::Constants::DATA_SOURCES[0][0] # Adding this for MKP support for dynamic lookup fields
    fd_class
  end

  def build_conditional_classes(field, field_name, fd_class)
    fd_class += ' dynamic_sections' if field.has_section?
    fd_class += ' tkt_cr_wrap' if field.field_type == 'default_description'
    fd_class += ' ml_predicted' if field.ml_prediction
    fd_class += ' hide' if @br_show_hide_fields.present? && @br_show_hide_fields.include?(field_name)
    fd_class
  end

  def build_field_options(fd_class, field, field_name, field_value)
    options = {class: fd_class, data: {original_value: field_value, ml_prediction: field.ml_prediction, field_section: field_name}}
    options[:data][:field_label_qa] = CGI.unescapeHTML(field.label) if field.field_type == 'custom_content' # Added data attribute field_label_qa for handling UI automation of content field
    options
  end

    def change_associated_tickets
      @change_associated_tickets ||= @item.list_incidents.visible
    end

    def change_associated_tickets_caused
      @change_associated_tickets_caused ||= @item.list_incidents_caused.visible
    end

    def change_associated_problems
      @change_associated_problems ||= @item.list_problems.visible
    end

    def problem_associated_tickets
      @problem_associated_tickets ||= @item.list_incidents.visible
    end

    def problem_associated_changes
      @problem_associated_changes ||= begin
        associated_changes = @item.list_changes
        associated_changes.try(:map) ? associated_changes.visible : associated_changes
      end
    end

    def add_due_by_time_placeholder(workflow_module)
      nested_vals = workflow_module ? [['{{ticket.due_by_time_iso}}', I18n.t("custom_reports.ticket.field.due_by_time_iso"), '', 'ticket_due_by_time_iso', { field_type: 'text' }]] : []
      ['{{ticket.due_by_time}}', I18n.t("custom_reports.ticket.field.due_by_time"), get_date_field_placeholder, 'ticket_due_by_time', {nested: nested_vals, field_type: 'text'}]
    end

    def get_date_field_placeholder
      return '' unless Account.current.er_timezone_message?
      I18n.t('js_translations.filter_component.placeholders.date_field_info')
    end

    def portal_customization_for(portal)
      @_portal_customization ||= Support::PortalCustomization.new(portal: portal, params: {}).call
    end

    def translate_module_name key
      ['requesters', 'departments'].include?(key) ? msp_content_change("search.#{key}") : I18n.t("search.#{key}")
    end

    def add_to_mod_hash mod_hash, mod_arr
      return unless privilege?(mod_arr[0])
      module_name = mod_arr[1]
      class_name = mod_arr[2] || module_name
      translation = mod_arr[3] || module_name
      mod_hash << { url: "/search/#{module_name}", module_name: translate_module_name(translation), class_name: "ficon-#{class_name}" }
    end

    def solutions_tab
      if !current_portal.solution_categories.empty?
        ['/solution/categories', :solutions, solutions_visibility?]
      else
        ['#', :solutions, false]
      end
    end

    def solutions_visibility?
      allowed_in_portal?(:open_solutions) && any_workspace_privilege?(:view_solutions)
    end

    def solutions_menu
      show_kbase_insights_menu? ? [ kbase_group, :Solutions, :solutions, :solutions , nil, show_kbase_insights_menu?] : [SOLUTIONS_PATH[:all_articles], :solutions, solutions_visibility?, :solutions]
    end

    def kbase_group
      [
        [SOLUTIONS_PATH[:all_articles], :kbase, solutions_visibility?, :kbase],
        [SOLUTIONS_PATH[:kbase_insights], :kbase_insights, show_kbase_insights_menu?, :kbase_insights]
      ]
    end

    def show_kbase_insights_menu?
      Account.current.kbase_insights_temp_flag_enabled? ? Account.current.kbase_insights_page_visible? : knowledge_insights_enabled?
    end

    def knowledge_insights_enabled?
      any_workspace_privilege?(:publish_solution) && any_workspace_privilege?(:view_manage_knowledge_cues) && feature?(:kbase_insights) && feature?(:kbase_insights_onboard)
    end

    def additional_settings?
      current_account.account_additional_settings_from_cache.additional_settings.nil?
    end

    def can_view_welcome_page?
      privilege?(:view_admin) && additional_settings?
    end

    def tour_button(text, tour_id)
      ""
    end

    # This helper is for the partial expanded/_ticket.html.erb
    def requester(ticket)
      if privilege?(:view_contacts)
        "<a class='user_name' href='/users/#{ticket.requester.id}' target='_blank'>
            <span class='emphasize'>#{h(ticket.requester.display_name)}</span>
         </a>".html_safe
      else
        "<span class='user_name emphasize'>#{h(ticket.requester.display_name)}</span>".html_safe
      end
    end

  # This helper is for the partial expanded/_ticket.html.erb
    def check_quick_action_permission(item)
      privilege?(:edit_ticket_properties, item) ? 'quick-action dynamic-menu' : ''
    end

    def will_paginate(collection_or_options = nil, options = {})
      if collection_or_options.is_a? Hash
        options, collection_or_options = collection_or_options, nil
      end
      super *[collection_or_options, options].compact
    end

    def can_make_calls(number, class_name=nil)
      content_tag(:span, number, { :'data-phone-number' => "#{number}",
        :class => "can-make-calls #{class_name}" })
    end

    def screenr_visible_in?(current_page, allowed_pages)
      @screenr_configs_hash ||= get_app_config("screenr")
      (allowed_pages || []).each do |check_page|
        return true if current_page == check_page && (@screenr_configs_hash.has_key?(:"visible_#{check_page}") ? @screenr_configs_hash[:"visible_#{check_page}"] == '1' : true )
      end
      return false

      location=="agent_ticket" && configs_hash[:visible_agent_ticket]=="1"
    end

    def shortcut(key)
      Shortcut.get(key)
    end

    def shortcuts_enabled?
      logged_in? and current_user.agent? and current_user.agent.shortcuts_enabled?
    end

    def email_template_settings
      current_account.account_additional_settings_from_cache.email_template_settings.to_json
    end

    def current_platform
      os = UserAgent.parse(request.user_agent).os || 'windows'
      ['windows', 'mac', 'linux'].each do |v|
        return v if os.downcase.include?(v)
      end

      return nil
    end

    def modifier(key)
      platform = current_platform || "windows"
      Shortcut::MODIFIER_KEYS[key.to_sym][platform.to_sym].html_safe
    end

    def moderation_enabled?
      current_account.features_included?(:moderate_all_posts) || current_account.features_included?(:moderate_posts_with_links)
    end

    def font_icon(name, opts = {})
      opts[:class] = font_class(name, opts[:size], opts[:class])
      content_tag :i, "", opts
    end

    def font_class(name, size = nil, more_classes = "")
      _class = []
      _class << "ficon-#{name.to_s}"
      _class << "fsize-#{size}" if size.present?
      _class << more_classes
      _class.join(" ")
    end

    def generate_breadcrumbs(params, form=nil, *opt)
      carray = params[:controller].split("/")
      opt = Hash[*opt.flatten]
      opt[:show_button] =  true if opt[:show_button].nil?
      options = {
        :controller_name => carray.last.singularize.downcase, #Used for generating translations and url
        :form_object => form,
        :object_id => params[:id],
        :new_url => opt[:new_url], #URL for new button
        :new_url_class => opt[:new_url_class], # Extra classes for new url button
        :module_name => opt[:module_name] || (carray.size == 1 ? :admin : carray.first.singularize.downcase.to_sym), #Itil or Helpdesk for translation and url generation
        :sub_module_name => opt[:sub_module_name] || (carray.size < 2 ? nil : carray.second.singularize.downcase.to_sym),
        :force_admin => opt[:force_admin], #Force to show admin logo instead of back to
        :force_index => opt[:force_index], #Force index breadcrumbs on any page if form present
        :action => opt[:action] || get_action(form, params, opt), #get action name
        :redirect_to_admin => opt[:redirect_to_admin], #Used to overwrite cancel url to redirect back to admin page
        :show_new_button => opt[:show_button], #Show new button on index page (boolean)
        #the function breadcrumb_show_buttons will not render delete button in show page, when show_delete_button is set as false
        :show_delete_button => opt.fetch(:show_delete_button, opt[:show_button]),
        :form_tag_present => opt[:form_tag_present],
        :extra_buttons_html => opt[:extra_buttons_html], #Additional buttons to be created using html
        :submit_text => opt[:submit_text], #Translation key for submit button
        :cancel_text => opt[:cancel_text], #Translation key for cancel button
        :back_text => opt[:back_text], #Translation key for back to  link
        :cancel_url => opt[:cancel_url],
        :back_url => opt[:back_url],
        :no_admin_text => opt[:no_admin_text],
        :title => opt[:title], #Title for the links
        :page_title => opt[:page_title], #Page Title for breadcrumbs last level
        :feature => opt[:feature], #Required for place where button is enabled/disabled depending on feature? check
        :force_reports => opt[:force_reports], # show "<- All Reports" instead of "<- Back to All Reports"
        submit_btn_additional_classes: opt[:submit_btn_additional_classes],
        ignore_path: opt[:ignore_path], # For secondary header render title alone
        parent_breadcrumbs: opt[:parent_breadcrumbs],
        show_dd: current_account.emb_modern_ui_switcher?
      }
      if !opt[:no_sticky_header]
        content_tag(:div, (send("generate_breadcrumb_headers", options) +
          content_tag(:div, "", :class => "clear")), :class => "tkt-details-sticky", :id => "sticky_header",
            :"data-sticky-bottom" => "true", :"data-collapsed" => "true", :"data-scroll-top" => "true",
            :rel => "sticky").html_safe
      else
        content_tag(:div, (send("generate_breadcrumb_headers", options) +
          content_tag(:div, "", :class => "clear")), :class => "non-sticky").html_safe
      end
    end

    def static_assets_manifest
      @@static_assets_manifest ||= {
        js: AssetLoader.js_assets,
        # css: {},
        ember_js: AssetLoader.ember_js_assets
      }
    end

    def asset_manifest(type)
      return {} unless type.eql?(:js) || type.eql?(:ember_js) # || type.eql?(:css)
      return AssetLoader.public_send("#{type}_assets") if Rails.env.development?
      static_assets_manifest[type]
    end

    def itil_search_results
      html_content = ""
      [%w(itil_problem problems),
       %w(itil_change changes),
       %w(itil_release releases release),
       %w(alert alerts),
       %w(cmdb_configitem inventory),
       %w(cmdb_contract contracts),
       %w(project projects project_mgmt),
       %w(project_tasks projects project_mgmt),
       %w(solution_article solutions)
      ].each do |x|
        module_name, translation_key, class_name = x[0], x[1], x[2] || x[1]
        html_content << content_tag(:section, class: "#{module_name}_results nav_search_section") do
          concat(
            content_tag(:div, class: "nav_search_title") do
              concat(content_tag(:i, '', class: "ficon-#{class_name}"))
              concat(content_tag(:h4, t("search.#{translation_key}")))
            end
          )
          concat(content_tag(:ul, '', class: "results"))
        end
      end
      html_content.html_safe
    end

    def render_crm_widgets
      output = ""
      CRM_APPS.each do |crm_app|
        if is_application_installed?(Integrations::Constants::APP_NAMES[crm_app])
          output << %(<li><a href="#contact_info_#{crm_app}" class="requester-info-sprite requester-info-#{crm_app}">#{crm_app}</a></li>)
        end
      end
      output.html_safe
    end

    def render_crm_apps
      output = ""
      CRM_APPS.each do |crm_app|
        if is_application_installed?(Integrations::Constants::APP_NAMES[crm_app])
          output << %(<div id="contact_info_#{crm_app}" class='requester_tab'>)
          @liquid_objects = {"requester" => @ticket.requester}
          widget_code = get_app_widget_script(Integrations::Constants::APP_NAMES[crm_app], "#{crm_app}_widget", @liquid_objects)
          output << %(<textarea class="hide"><div id="#{crm_app}">)
          output << Liquid::Template.parse(widget_code).render("ticket" => @ticket)
          output << %(</div></textarea></div>)
        end
      end
      output.html_safe
    end

    def render_jira_widget(jira_integrated_resource, render_location, widget_name, container_id)
      output = ""
      @item ||= @ticket
      @liquid_objects = {"requester" => @item.requester, "item" => @item, "agent" => @agent, "integrated_resource" => jira_integrated_resource, "location" => render_location, "container_id" => container_id}
      widget_code = get_app_widget_script("jira", widget_name, @liquid_objects)
      widget_code = widget_code.gsub("item.description_text", "item.description_text | h | escape")
      widget_code = widget_code.gsub("}}", " | encode_html}}")
      output << %(<textarea rel="lazyload">)
      output << Liquid::Template.parse(widget_code).render("item" => @item).html_safe
      output << %(</textarea>)
      output.html_safe
    end

    def new_ticket_button
      if !privilege?(:helpdesk_actions) && allowed_in_portal?(:anonymous_tickets)
        headers = %(
          <div class="btn-group">
            <a class="btn" title="#{t('header.submit_a_ticket')}" href="#{new_support_ticket_path}">#{t('header.submit_a_ticket')}</a>
          </div>
      )
      else
        create_button_html = if !classic_ui_enabled?
          %(<a href="#" class="create-button" data-toggle="dropdown" id="top_nav_new" aria-label="#{t('common_js_translations.new')}" aria-expanded="false" aria-haspopup="true" role="button">
            #{inline_svg_tag("nav-icons/create.svg")}
          <div class="create-text">#{t('common_js_translations.create_btn_text')}</div>
        </a>)
        else
          %(<a href="#" class="icon_container primary_icon_container" data-toggle="dropdown" id="top_nav_new" aria-label="#{t('common_js_translations.new')}" aria-expanded="false" aria-haspopup="true" role="button"> #{inline_svg_tag("nav-icons/add-new.svg")} </a>)
        end
        headers = %(
        <div>
          #{create_button_html}
          <ul id="top_nav_new_list" class="dropdown-menu">)
            if privilege?(:helpdesk_actions)
              new_inc_text = new_inc_tooltip = I18n.t('itil.ticket.ticket')

              item_html = new_item_header_html(new_inc_text, I18n.t('itil.ticket.ticket_text'))
              item_html_mim = new_item_header_html(I18n.t('itil.major_incident'), I18n.t('itil.ticket.mi_ticket_text'))
              mim_tooltip = I18n.t('itil.major_incident')
              # redirection code with Pjax - when clicking new incident
              headers << %(<li> "#{pjax_link_to(%(<div class="nav_new_icon_container"><i class="i-incident"></i></div>#{item_html}).html_safe, Ticket::PathHelper.ember_new_ticket_path, { "data-keybinding": "g n", "title": "#{new_inc_tooltip}"}, {name: 'tickets.new'})}" </li>)
              create_mi_button = %(<li> "#{pjax_link_to(%(<div class="nav_new_icon_container"><i class="i-major_incident"></i></div>#{item_html_mim}).html_safe, Ticket::PathHelper.ember_new_major_incident_ticket_path, { "data-keybinding": "g n", "title": "#{mim_tooltip}"}, {name: 'tickets.major-incident.new'})}" </li>)
              if feature?(:major_incident) && (mi_workspaces = Account.current.major_incident_enabled_workspaces).length > 0
                if Workspace.multi_workspace_mode?
                  mi_workspaces.each do |workspace|
                    headers << create_mi_button and break if current_user.privilege?(:mi_create, nil, options: { workspace_id: workspace.display_id })
                  end
                else
                  # In single workspace mode for non-ember and global modules, global workspace will be returned as the current workspace.
                  # We have to pass the primary workspace for privilege check. Otherwise, the privilege check will happen for the Global workspace and return false.
                  headers << create_mi_button if current_user.privilege?(:mi_create, nil, options: { workspace_id: Workspace.primary_workspace_display_id })
                end
              end

              headers << service_request_header if current_account.features_included?(:service_catalog)
              pcr_header_with_ember_check(headers) if current_account.features_included?(:itil_modules)
              # headers << normal_service_request if current_account.is_service_request_visible? && current_user.try(&:agent?)
            end
            add_cmdb_assets_button(headers) if current_account.itam_enabled?
            add_contract_button(headers) if current_account.features_included?(:contract)
            add_purchase_order_button(headers) if current_account.features_included?(:purchase_order) && any_workspace_privilege?(:create_and_edit_purchase_orders)
            add_create_fr_project_button(headers) if current_account.fr_pm_enabled? && (any_workspace_privilege?(:manage_all_projects) || any_workspace_privilege?(:manage_own_projects))
            add_onboarding_request_button(headers) if current_account.features_included?(:employee_onboarding) && (current_user&.onboarding_user? || current_user&.privilege?(:view_admin))
            add_offboarding_request_button(headers) if current_account.features_included?(:offboarding) && (current_user&.offboarding_user? || current_user&.privilege?(:view_admin))
            add_journeys_button(headers) if current_account.journeys_enabled? && ( initiate_journey_access? || current_user&.privilege?(:view_admin))
            WorkspaceStrategies::Helpers::Workspace.fetch('create_new_client_button', headers, new_item_header_html(I18n.t('clients.client'), I18n.t('clients.create_a_client'))) if current_user&.privilege?(:manage_workspace)
            add_invite_new_agents_button(headers) if can_invite_agents?
            headers << %(
          </ul>
        </div>
        )
      end
    end

  def initiate_journey_access?
    return false unless current_user && Account.current.journeys_enabled?
    response = ::Journeys::ApiHelper.fetch_data(:verify_stakeholder, {})
    response.present? ? response['result'] || false : false
  end

  def show_task_dashboard?
    %i(manage_tickets view_problems view_changes view_releases view_projects manage_ticket_tasks).each do |prv|
      return true if any_workspace_privilege?(prv)
    end
    false
  end

  def show_ember_task_dashboard?
    current_user&.agent?
  end

  def show_ai_agents?
    current_user&.show_ai_agents?
  end

    def service_request_header
      new_sr_text = I18n.t('itil.ticket.request')
      item_html = new_item_header_html(new_sr_text, I18n.t('itil.ticket.request_text'))
      %(<li> "#{pjax_link_to(%(<div class="nav_new_icon_container"><i class="i-service_request"></i></div>#{item_html}).html_safe, Ticket::PathHelper.ember_service_request_path, {"title": "#{new_sr_text}"}, {name: 'catalog.request-items.index'})}" </li>)
    end

  # Release ember module will be added here
  ITIL_EMBER_MOD_BUTTONS = { 'problem' => :problems, 'change' => :changes, 'release' => :releases }

  def pcr_header_with_ember_check(headers)
    ITIL_EMBER_MOD_BUTTONS.each do |mod, val|
      if any_workspace_privilege?("create_#{mod.pluralize}".to_sym) || any_workspace_privilege?("manage_#{mod.pluralize}".to_sym)
        # redirection code with Pjax - when clicking new pcr module on top nav
        item_html = new_item_header_html(I18n.t("breadcrumb.#{mod}_singular"), I18n.t("itil.#{mod}.#{mod}_text"))
        headers <<  %(<li> "#{pjax_link_to(%(<div class="nav_new_icon_container"><i class="i-#{val}"></i></div>#{item_html}).html_safe, Itil::PcrPathHelper.send(:ember_new_path, mod) , {"title": I18n.t("itil.#{mod}.new.title")}, {name: "#{val}.new"})}" </li>)
      end
    end
  end

    # ITIL Related Methods ends here

    #Helper method for rendering only base error messages
    def base_error_messages obj
      if obj.errors.present?
        error_list = obj.errors[:base].collect{ |msg| content_tag('li', msg)}.join(" ").html_safe
        content_tag('div', content_tag('ul', error_list), :id => "errorExplanation", :class => "errorExplanation")
      end
    end

    def password_policies_for_popover
      return "" if (@password_policy.nil? or @password_policy.new_record?)
      list = ""
      @password_policy.policies.collect do |policy|
        case policy
        when :minimum_characters, :cannot_be_same_as_past_passwords
          list.concat(content_tag :li, t("admin.security.password_policy_popover.#{policy.to_s}", :count => @password_policy.configs[policy.to_s]) )
        when :cannot_contain_user_name, :atleast_an_alphabet_and_number,
          :have_mixed_case, :have_special_character
          list.concat(content_tag :li, t("admin.security.password_policy_popover.#{policy.to_s}") )
        end
      end
      content_tag :ul, list
    end

    def get_tag_values(tag_item)
      escape_javascript(tag_item.tags.collect { |tag| tag.name }.join(',').html_safe)
    end

    def new_ticket_path(ticket_type = nil)
      ticket_type ? send("new_#{namespace_application}_ticket_path", {ticket_type: ticket_type}) : send("new_#{namespace_application}_ticket_path")
    end

    def normal_service_request
      %(<li><a title="#{t('itil.new_service_request')}" href="#{new_ticket_path('service_request')}"> #{t('itil.service_request')}</a></li>)
    end

    def demodulize_item item
      item.class.to_s.demodulize.downcase
    end

    # returns css class for unread notifications indication
    def notification_present?(user = current_user)
      latest_timestamp > user.notification_timestamp.to_i ? :notification_present : nil
    end

    def latest_timestamp
      MemoizeUntil.hour(:product_notification) {
        $redis_others.get(Redis::RedisKeys::PRODUCT_NOTIFICATION).to_i
      }
    end

  def get_store_data
    @groups_list ||= current_account.groups_from_cache.inject([]) do |res,group|
      res << {id: group.id, name: group.name}
    end
    {:group => @groups_list}.to_json
  end

  def bulk_translate(key_constant,key_index,value_index) #Translation key index, index of label for the key
    key_constant.collect do |i|
      [I18n.t(i[key_index]),i[value_index]]
    end
  end

  # will remove this method itself as part of ERM flag cleanup
  def check_custom_mailbox_status
    return unless can_show_custom_mailbox_old_error_banner?
    content_tag('div', "#{t('custom_mailbox_error')} <a href='#{admin_email_configs_path}' target='_blank'> #{t('imap_mailbox_error')} </a>".html_safe, class: "alert-message block-message full-width", id: "mailbox-alert")
  end

  def can_show_custom_mailbox_old_error_banner?
    current_account.features_included?(:mailbox) && !current_account.custom_mailbox_enhancements? && current_account.custom_mailbox_errors?
  end

  def get_mailbox_params
    key = Redis::RedisKeys.key(:email_oauth_params, current_user.id)
    mailbox_data = BaseRedis.get_full_hash(key)
    BaseRedis.remove_key(key) unless mailbox_data.nil?
    mailbox_data.presence
  end

  # nested_translations is tailor made for freshrelease translations in workflow
  def nested_translations(root_key)
    I18n.t(root_key).each_with_object({}) do |item, output|
      key = "#{root_key}.#{item.first.to_s}"
      if item.last.is_a?(Hash)
        output[item.first] = nested_translations(key)
      else
        output[item.first] = I18n.t(key)
      end
    end
  end

  def can_view_workloads?
    return false if current_user.nil?
    return false if current_user.business_agent?
    current_account.workload_management_enabled? && current_user.manage_own_workload?
  end

  def get_ref_wf_type(module_type)
    return 'configitem' if module_type.eql?('asset') # <%# asset is called configitem in execution logs %>
    return 'ittask' if module_type.eql?('task') # <%# task is called ittask in execution logs %>
    module_type
  end

  def essentials_content_change(content, ele = {})
    current_account.esm_cloud_type? ? I18n.t("#{content}_essentials", **ele) : CustomTranslate.by_strategy(content, **ele)
  end

  # problem change release modules are not available
  def pcr_disabled_content_change(content, ele = {})
    Workspace.current&.features_included?(:itil_modules) ? I18n.t(content, **ele) : CustomTranslate.public_send(current_account.esm_cloud_type? ? "by_cloud_strategy" : "by_strategy", "#{content}_ticket", **ele);
  end

  def sentry_enabled?
    SENTRY_CONFIG[:enabled]
  end

  # :nocov:
  def fe_logger_enabled?
    key = Itil::RedisKeys::FE_LOGGER % {region: PodConfig['CURRENT_POD']}
    BaseRedis.get_key(key).present?
  end

  def script_attrs(attrs = {})
    fe_logger_enabled? ? {crossorigin: 'anonymous'}.merge!(attrs) : attrs
  end

  # add query params to script src to prevent loading cached files with crossorigin
  def script_params
    fe_logger_enabled? ? '?crossorigin=true' : ''
  end
  # :nocov:

  def can_mark_verify?(user)
    user.mark_user_as_verified_enabled? && user.not_activated? && !current_account.msp_enabled? && current_user.privilege?(:admin_tasks) && current_account.org_password_policy_enabled? && current_user.organisation_admin?
  end

  def can_show_empty_state?
    @can_show_empty_state ||= current_account.na_region_signup? && current_account.subscription_from_cache.trial? && current_account.workspaces.single_workspace_mode
  end
end
