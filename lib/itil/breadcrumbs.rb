module Itil::Breadcrumbs
  include Itil::RouteHelper

  BASE_NAVS =  [
    [ :dashboard,    "header.tabs.dashboard",      "helpdesk_formatted_dashboard_path"],
    [ :ticket,       "header.tabs.tickets",      "helpdesk_tickets_path"],
    [ :problem,      "header.tabs.problems",     "itil_problems_path"],
    [ :change,       "header.tabs.changes",      "itil_changes_path"],
    [ :release,      "header.tabs.releases",      "itil_releases_path"],
    [ :cmdb,         "header.tabs.cmdb_assets",      "cmdb_items_path"],
    [ :contract,     'header.tabs.contracts',   %w(cmdb_contract_filter_default_path active)],
    [ :project,      'breadcrumb.projects',       "projects_path"],
    [ :solution,     "header.tabs.solutions",      "solution_categories_path"],
    [ :admin,        "header.tabs.admin",        "admin_home_index_path"],
    [ :settings,     "header.tabs.admin",        "settings_admin_home_index_path"],
    [ :reports,      "header.tabs.standard_reports",        "itil_reports_path"]
  ]
  
  BASE_NAVS_BY_TITLE = Hash[BASE_NAVS.map { |i| [i[0], i[1]] }]
  BASE_NAVS_BY_URL = Hash[BASE_NAVS.map { |i| [i[0], i[2]] }]

  def get_action(form_object, params, options)
    if options[:force_index]
      "index"
    elsif form_object && ["index","update","show","cancel","csv"].include?(params[:action])
      "edit"
    elsif params[:action] == "create"
      "new"
    elsif ["new", "edit", "show", "index","clone_rule"].include? params[:action]
      params[:action]
    else
      "edit"
    end
  end

  def module_text(module_name, controller_name, action="index")
    (module_name.nil? ? "" : module_name + ".") + ("#{controller_name}.#{action}")
  end

  def module_url(module_name, controller_name)
    (module_name.nil? ? "" : module_name + "/") + ("#{controller_name.pluralize}")
  end

  def breadcrumbs_delimiter
    content_tag(:i, "", :class => is_current_language_rtl? ? "ficon-arrow-left delimiter" : "ficon-arrow-right delimiter" )
  end

  def generate_breadcrumb_headers(options={})
    buttons = begin
      if options[:feature].blank?
        options[:show_new_button] ? send("breadcrumb_#{options[:action]}_buttons", options) : ""
      else
        generate_feature_buttons(options[:feature])
      end
    end
    buttons = buttons + (options[:extra_buttons_html]) unless options[:extra_buttons_html].blank?

    if current_user.privilege?(:view_admin)
      options[:admin_settings_url] = resource_locator('admin_home_index', :index, return_path: true)
    else
      options[:admin_settings_url] = BASE_NAVS_BY_URL[:settings]
    end
    # Determine the header rendering logic based on ignore_path flag
    if options[:ignore_path]
      send("breadcrumb_title_header", options) + content_tag(:div, buttons.html_safe, class: "pull-right buttons_container")
    else
      send("breadcrumb_left_#{options[:action]}_header", options) + content_tag(:div, buttons.html_safe, class: "pull-right buttons_container")
    end
  end

  def breadcrumb_title_header(options = {})
    html = content_tag(:h3, options[:page_title], class: "title") unless options[:page_title].blank?
    content_tag(:div, html, class: "header-opt-menu pull-left")
  end

  def breadcrumb_left_index_header(options = {})
    location_str = options[:back_text] || options[:controller_name].split("/").last.humanize.titleize.pluralize
    back_url = options[:back_url] || "/#{module_url(options[:module_name].to_s, options[:controller_name])}"

    if options[:no_admin_text].present?
      html = content_tag(:h3, options[:no_admin_text], class: "title")
      content_tag(:div, content_tag(:div, html, class: "header-opt-menu pull-left breadcrumb-title"), class: "#{options[:controller_name]}_header breadcrumbs_header")
    else
      # Always use array-based approach for flat structure
      breadcrumb_items = build_base_breadcrumbs(options)
      add_parent_breadcrumbs(breadcrumb_items, options)

      # Add location link if back_text is present
      breadcrumb_items << link_to(location_str, back_url) if options[:back_text].present?

      # Add page title
      add_page_title(breadcrumb_items, options)

      # Always use render_breadcrumbs for flat structure
      html = render_breadcrumbs(breadcrumb_items)
      content_tag(:div, content_tag(:div, html, class: "header-opt-menu pull-left breadcrumb-title"), class: "#{options[:controller_name]}_header breadcrumbs_header")
    end
  end

  def breadcrumb_left_show_header(options = {})
    location_str = options[:back_text] || options[:controller_name].split("/").last.humanize.titleize.pluralize
    back_url = options[:back_url] || "/#{module_url(options[:module_name].to_s, options[:controller_name])}"

    if options[:no_admin_text].present?
      html = content_tag(:h3, options[:no_admin_text], class: "title")
      content_tag(:div, html, class: "#{options[:controller_name]}_header breadcrumbs_header")
    else
      breadcrumb_items = build_base_breadcrumbs(options)
      add_parent_breadcrumbs(breadcrumb_items, options)

      # Add location link based on conditions
      breadcrumb_items << link_to(location_str, back_url) if options[:back_text].present? || !options[:sub_module_name].to_s.eql?(options[:controller_name])

      # Add page title
      add_page_title(breadcrumb_items, options)

      # Always use render_breadcrumbs for flat structure
      html = render_breadcrumbs(breadcrumb_items)
      content_tag(:div, html, class: "#{options[:controller_name]}_header breadcrumbs_header")
    end
  end

  def breadcrumb_left_new_header(options = {})
    return breadcrumb_left_index_header(options) if options[:force_admin]

    location_str = options[:back_text] || options[:controller_name].split("/").last.humanize.titleize.pluralize
    back_url = options[:back_url] || "/#{module_url(options[:module_name].to_s, options[:controller_name])}"

    breadcrumb_items = build_base_breadcrumbs(options)
    add_parent_breadcrumbs(breadcrumb_items, options)

    breadcrumb_items << link_to(t('custom_reports.navigate.all_reports'), back_url) if options[:force_reports]
    breadcrumb_items << link_to(location_str, back_url) if options[:back_text].present? || !options[:sub_module_name].to_s.eql?(options[:controller_name])

    add_page_title(breadcrumb_items, options)
    html = render_breadcrumbs(breadcrumb_items)

    content_tag(:div, html, class: "#{options[:controller_name]}_header breadcrumbs_header")
  end

  alias_method :breadcrumb_left_clone_rule_header, :breadcrumb_left_new_header
  alias_method :breadcrumb_left_edit_header, :breadcrumb_left_new_header

  def build_base_breadcrumbs(options)
    label = BASE_NAVS_BY_TITLE[options[:module_name]] || BASE_NAVS_BY_TITLE[options[:sub_module_name]] || BASE_NAVS_BY_TITLE[:admin]
    url = BASE_NAVS_BY_URL[options[:module_name]] || BASE_NAVS_BY_URL[options[:sub_module_name]] || options[:admin_settings_url]
    [can_show_workspace(url) ? generate_workspace_name : link_to(I18n.t(label), send(*url), class: 'lightgrey')]
  end

  def add_parent_breadcrumbs(items, options)
    return unless options[:parent_breadcrumbs].present? && options[:show_dd]

    options[:parent_breadcrumbs].each do |breadcrumb|
      items << link_to(breadcrumb[:text], breadcrumb[:url])
    end
  end

  def add_page_title(items, options)
    items << content_tag(:span, options[:page_title]) if options[:page_title].present?
  end

  def breadcrumb_index_buttons(options = {})
    if options[:new_url].blank?
      new_url = "/#{module_url(options[:module_name].to_s, options[:controller_name])}/new"
    else
      new_url = options[:new_url]
    end
    title = options[:title] || t("#{module_text(options[:module_name].to_s, options[:controller_name], "new")}")
    link_to(title, new_url, :class => "btn btn-primary #{options[:new_url_class]}")
  end

  def breadcrumb_show_buttons(options = {})
    link_to(t("#{module_text(options[:module_name].to_s, options[:controller_name], "edit")}"),
              ("/#{module_url(options[:module_name].to_s, options[:controller_name])}/#{options[:object_id]}/edit"),
              :class => "btn btn-primary") +
    (options[:show_delete_button] ? (link_to(t("#{module_text(options[:module_name].to_s, options[:controller_name], "delete")}"),
                                          "/#{module_url(options[:module_name].to_s, options[:controller_name])}/#{options[:object_id]}",
                                          :class => "btn", :method => :delete)
                                ) : "")
  end

  def breadcrumb_new_buttons(options = {})
     if options[:cancel_url]
      link_url = options[:cancel_url]
    else 
      if options[:redirect_to_admin]
        link_url = "/admin/home"
      else
        link_url = "/#{module_url(options[:module_name].to_s, options[:controller_name])}"
      end
    end
    link_to(t("cancel"), link_url, :class => "btn")+ return_form_object(options, options[:submit_text].presence || "save")
  end

  alias_method :breadcrumb_clone_rule_buttons, :breadcrumb_new_buttons

  def breadcrumb_edit_buttons(options={})
    no_show_page = ["role", "email_config", "business_calendar", "sla_policy", "group", "cab", "va_rule", "supervisor_rule", "observer_rule", "scenario_automation"]
    if options[:cancel_url]
      link_url = options[:cancel_url]
    else
      if options[:redirect_to_admin]
        link_url = "/admin/home"
      else
        if no_show_page.include?(options[:controller_name])
          link_url = "/#{module_url(options[:module_name].to_s, options[:controller_name])}"
        else
          link_url = "/#{module_url(options[:module_name].to_s, options[:controller_name])}/#{options[:object_id]}"
        end
      end
    end
    link_to(t("#{options[:cancel_text].presence || "cancel"}"), link_url, :class => "btn") + return_form_object(options, options[:submit_text].presence || "update")
  end

  def return_form_object(options, translation_text)
    if options[:form_tag_present]
      submit_tag(t("#{translation_text}"), :class => "btn btn-primary has_attachment_form")
    else
      options[:form_object].submit(t("#{translation_text}"), :class => "btn btn-primary #{options[:submit_btn_additional_classes]} has_attachment_form")
    end
  end

  def generate_feature_buttons(feature)
    if feature?(feature.to_sym)
      success_feature_buttons
    else
      failure_feature_buttons
    end
  end

  def generate_workspace_name
    current_workspace = current_account.workspaces.single_workspace_mode ? current_account.workspaces.primary_workspace : current_account.workspaces.current
    return link_to(I18n.t(BASE_NAVS_BY_TITLE[:admin]), send(BASE_NAVS_BY_URL[:admin]), class: 'lightgrey') unless current_workspace
    is_msp_enabled = current_account.msp_enabled? || current_account.multi_account_msp_enabled?
    is_global_workspace = current_workspace&.global_workspace?
    return link_to(I18n.t(BASE_NAVS_BY_TITLE[:admin]), "/ws/#{current_workspace.display_id}/admin/home", class: 'lightgrey') if is_msp_enabled && !is_global_workspace
    unless is_global_workspace
      html = render partial: "admin/workspace/logo", locals: {
        workspace_id: current_workspace.display_id
      }
    end
    setting_page_link = link_to((is_global_workspace ? I18n.t("js_translations.workspace.global_settings.title") : current_workspace.name), "/ws/#{current_workspace.display_id}/admin/home", class: "settings-page-link #{'global-ws-link' if is_global_workspace }")
    html = html ? html + setting_page_link : setting_page_link
    html = html + content_tag(:div, content_tag(:div, I18n.t("js_translations.workspace.in_setup"), class: 'status-name'), class: 'ws-draft') if current_workspace.state.eql?(Workspace::WORKSPACE_STATE[:draft])
    content_tag(:div, html, class: 'ws-logo-name-wrapper')
  end

  def can_show_workspace(url)
    url.include?('admin_home')
  end

  # rubocop:disable Cop/CopDisableFinder, Rails/OutputSafety
  def render_breadcrumbs(breadcrumbs)
    # Always create a flat structure - no nesting
    flat_elements = []

    if breadcrumbs.length > 3
      first_breadcrumb = breadcrumbs.first
      last_two_breadcrumbs = breadcrumbs.last(2)
      middle_breadcrumbs = breadcrumbs[1...(breadcrumbs.length - 2)]

      # First breadcrumb element
      flat_elements << content_tag(:div, first_breadcrumb, class: 'breadcrumb-item')
      flat_elements << breadcrumbs_delimiter

      # Dropdown for middle breadcrumbs
      dropdown_html = content_tag(:div, class: 'breadcrumb-dropdown') do
        dropdown_toggle = content_tag(:a, '...', class: 'dropdown-toggle', role: 'button', data: { toggle: 'dropdown' }, aria: { haspopup: 'true', expanded: 'false' })

        dropdown_menu = content_tag(:ul, class: 'dropdown-menu') do
          middle_breadcrumbs.map { |breadcrumb| content_tag(:li, breadcrumb, class: 'breadcrumb-dropdown-item') }.join.html_safe
        end

        dropdown_toggle + dropdown_menu
      end

      flat_elements << dropdown_html
      flat_elements << breadcrumbs_delimiter

      # Last two breadcrumbs
      idx = 0
      while idx < last_two_breadcrumbs.length
        flat_elements << content_tag(:div, last_two_breadcrumbs[idx], class: 'breadcrumb-item')
        flat_elements << breadcrumbs_delimiter unless idx == last_two_breadcrumbs.length - 1
        idx += 1
      end
    else
      # Simple breadcrumbs - flat structure
      idx = 0
      while idx < breadcrumbs.length
        flat_elements << content_tag(:div, breadcrumbs[idx], class: 'breadcrumb-item')
        flat_elements << breadcrumbs_delimiter unless idx == breadcrumbs.length - 1
        idx += 1
      end
    end
    # Join all flat elements directly
    flat_elements.join.html_safe
  end
  # rubocop:enable Cop/CopDisableFinder, Rails/OutputSafety
end
