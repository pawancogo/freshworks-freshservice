module Change::ChangesHelper

  # include Wf::HelperMethods
  include Change::Filter
  include Itil::NoteActions
  include Itil::ItilHelperMethods
  include Ticket::TicketFilterMethods
  include Itil::ProbChangeRelFilterMethods
  include Itil::ApprovalHelperMethods
  include ProjectsHelper
  include Marketplace::ApiHelper
  include Cache::Memcache::Itil::FormTemplate
  include Change::AutoRefreshHelper
  
  CHANGES_TAB_WHITELIST = %w[#notes #tasks #incidents #problems #ci #activity #add_note #add_task #associations #ci_services #devops]

  def change_tabs
    tabs = change_tab_entries
    
    if current_account.features_included?(:cmdb)
      tabs.insert(2, ['ci' , t(ci_type_to_asset_type('itil.tab_section.cis')) , @item.cmdb_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).size, "icon-cube", view_tab_itil_change_path(tab_type: 'ci', id: @item.display_id)])
      tabs.insert(3, ['ci_services', t('itil.tab_section.impacted_services'), @item.cmdb_impacted_service_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).size, "icon-cube", view_tab_itil_change_path(tab_type: 'ci_services', id: @item.display_id)])
    end

    tabs.insert(4, ['associations' , t('js_translations.freshrelease.associations'), get_change_association_count, "", view_tab_itil_change_path(tab_type: 'associations', id: @item.display_id)])

    tabs.insert(0, ['devops', t('itil.tab_section.devops'), 0, '', '']) if current_account.devops_platform_enabled?

    ul tabs.map{ |t|
      next if !t[4].nil? && !t[4]
      link_to (t[1] + (content_tag :span, " (#{t[2]})", class: "#{ (t[2] == 0) ? 'hide' : ''}", id: "#{t[0]}Count")).html_safe, "##{t[0]}", "data-remote-load" => t[4], id: "#{t[0]}Tab", class: "#{t[3]} btn",
              "data-#{t[0]}-container" => ((t[0] == 'ci') ? "ci_request" : '')
    }, { class: "tabs", "data-tabs" => "tabs" }

  end
  
  def change_tab_entries
    [ 
      ['notes' , t('itil.tab_section.notes') , @item.conversation_count, "icon-pencil", view_tab_itil_change_path(tab_type: 'notes', id: @item.display_id)],
      ['tasks' , t('itil.tab_section.tasks') , @item.itil_tasks.exclude_archived_ws.size, "icon-signup", view_tab_itil_change_path(tab_type: 'tasks', id: @item.display_id)],
      ['activity' , t('itil.tab_section.activities') , 0, "icon-busy", ""]
    ]
  end
  
  def resolution_time_in_words
    hours, minutes, _ = @item.resolution_time_bhrs.split(':').map(&:to_i)
    return t('ticket.resolution_hours_immediately') if hours < 1 && minutes < 1
    hour_str = hours.to_s + ((hours == 1) ? 'hr' : 'hrs') if hours > 0
    min_str = minutes.to_s + ((minutes == 1) ? 'min' : 'mins') if minutes > 0
    "#{hour_str} #{min_str}".strip
  end

  def show_change_associtaions_tab?
    itil_module_check =  @item.list_incidents.visible.size > 0 || @item.list_incidents_caused.visible.size > 0 || @item.list_problems.visible.size > 0 || !@item.release.nil?
    project_module_check = (current_account.features_included?(:project) && !@item.project_id.nil?)
    freshrelease_check = is_freshrelease_enabled && associated_freshrelease_item_count(@item.display_id, "Itil::Change")
    itil_module_check ||  project_module_check || freshrelease_check
  end

  def subject_style(changes)
    "new"
  end

  def filter_list
    filter_list = Change::Filter.selector_names.map do |s|
      fd_menu_link(s[1] , "/itil/changes/filter/#{s[0]}" , current_filter.eql?(s[0].to_s))
    end
  end

  def current_filter
    stored_key = params[:filter_key] || params[:filter_name]
    stored_key ? stored_key : (!cookies[:changes_filter_name].blank? ? cookies[:changes_filter_name] : "my_open")
  end

  def current_wf_order
    (params[:wf_order] ? params[:wf_order] : ( (!cookies[:changes_wf_order].blank?) ? cookies[:changes_wf_order] : "created_at" )).to_sym
  end

  def current_wf_order_type
    (params[:wf_order_type] ? params[:wf_order_type] : ( (!cookies[:changes_wf_order_type].blank?) ? cookies[:changes_wf_order_type] : "desc" )).to_sym
  end

  def cookie_sort
     "#{current_wf_order} #{current_wf_order_type}"
  end

  def current_selector_name
    translate_selector_name(current_filter.to_sym)
  end

  def change_pagination_html(options,full_pagination=false)
    itil_pagination_html("/itil/changes", options, full_pagination)
  end

  def manage_changes?
    privilege?(:create_changes) || privilege?(:edit_changes) || privilege?(:manage_changes)
  end

  def top_views(selected = "my_open", dynamic_view = [], show_max = 1)
    default_view_settings(selected, dynamic_view, show_max)
  end

  def mod
    "changes"
  end

  def valid_filter_name? filter_key
    unless filter_key.blank?
      return true if Itil::Filters::CustomChangeFilter.default_field_filters.key?(filter_key.to_sym) || current_account.change_filters.my_filters(current_user, :change).map(&:id).include?(filter_key.to_i)
    end
    false
  end

  private

  def fetch_association_fields
    Itil::ApiChangeConstants::CHANGE_ASSOCIATION_FIELDS
  end

  def fetch_association_asset_fields
    Itil::ApiChangeConstants::CHANGE_ASSOCIATION_ASSETS_FIELDS
  end

  def fetch_association_inventory_and_services_fields
    Itil::ApiChangeConstants::CHANGE_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS
  end

  def associated_asset_field_type
    'associated_assets_types'.freeze
  end

  def impacted_service_field_type
    'services_types'.freeze
  end

  def requester_department_field_type
    'requester_dept_ids'.freeze
  end
end
