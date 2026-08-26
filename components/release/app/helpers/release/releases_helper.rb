module Release::ReleasesHelper
  #include Wf::HelperMethods
  include Release::Filter
  include Itil::NoteActions
  include Itil::ItilHelperMethods
  include Ticket::TicketFilterMethods
  include Itil::ProbChangeRelFilterMethods
  
  RELEASES_TAB_WHITELIST = ["#notes","#tasks","#changes","#ci","#activity","#add_note","#add_task","#associations"] 
  
  def release_tabs
    tabs = [ ['notes' , t('itil.tab_section.notes') , @item.conversation_count, "icon-pencil", view_tab_itil_release_path(tab_type: 'notes', id: @item.display_id)],
            ['tasks', t('itil.tab_section.tasks') , @item.itil_tasks.exclude_archived_ws.size, "icon-signup", view_tab_itil_release_path(tab_type: 'tasks', id: @item.display_id)],
            ['activity' , t('itil.tab_section.activity') , @item.activities.size, "icon-busy", view_tab_itil_release_path(tab_type: 'activity', id: @item.display_id)]
          ]

    if current_account.features_included?(:cmdb)
      tabs.insert(2 , ['ci' , t(ci_type_to_asset_type('itil.tab_section.cis')) , @item.config_items.exclude_archived_ws.size, "icon-cube", view_tab_itil_release_path(tab_type: 'ci', id: @item.display_id)])
    end

    association_count = @item.itil_changes.visible.exclude_archived_ws.size
    tabs.insert(3, ['associations' , t('js_translations.freshrelease.associations'), association_count, "", view_tab_itil_release_path(tab_type: 'associations', id: @item.display_id)])

    ul tabs.map{ |t|
              next if !t[4].nil? && !t[4]
              link_to (t[1] + (content_tag :span, "(#{t[2]})", :class => "#{ t[2] == 0 ? 'hide' : ''}", :id => "#{t[0]}Count")).html_safe, "##{t[0]}", "data-remote-load" => t[4], :id => "#{t[0]}Tab", :class => "#{t[3]} btn"
               }, { :class => "tabs", "data-tabs" => "tabs" }
  end

  def subject_style(problem)
    return "new"
  end

  def filter_list
    filter_list = Release::Filter.selector_names.map do |s|
      fd_menu_link(s[1] , "/itil/releases/filter/#{s[0].to_s}" , current_filter == s[0].to_s)
    end

  end

  def current_filter
    stored_key = params[:filter_key] || params[:filter_name]
    stored_key ? stored_key : (!cookies[:releases_filter_name].blank? ? cookies[:releases_filter_name] : "my_open")
  end

  def current_wf_order
    (params[:wf_order] ? params[:wf_order] : ( (!cookies[:releases_wf_order].blank?) ? cookies[:releases_wf_order] : "created_at" )).to_sym
  end

  def current_wf_order_type
    (params[:wf_order_type] ? params[:wf_order_type] : ( (!cookies[:releases_wf_order_type].blank?) ? cookies[:releases_wf_order_type] : "desc" )).to_sym
  end

  def cookie_sort
     "#{current_wf_order} #{current_wf_order_type}"
  end

  def current_selector_name
    translate_selector_name(current_filter.to_sym)
  end

  def release_pagination_html(options,full_pagination=false)
    itil_pagination_html("/itil/releases", options, full_pagination)
  end

  def manage_releases?
    privilege?(:create_releases) || privilege?(:edit_releases) || privilege?(:manage_releases)
  end

  def top_views(selected = "my_open", dynamic_view = [], show_max = 1)
    default_view_settings(selected, dynamic_view, show_max)
  end

  def mod
    "releases"
  end

  def valid_filter_name? filter_key
    unless filter_key.blank?
      return true if Itil::Filters::CustomReleaseFilter.default_field_filters.key?(filter_key.to_sym) || current_account.release_filters.my_filters(current_user, :release).map(&:id).include?(filter_key.to_i)
    end
    false
  end

  def show_empty_state?
    return can_show_empty_state? && manage_releases? && !current_account.releases.exists?
  end

  def empty_state_config
    config = {
      module: 'release',
      moduleKey: 'release',
      title: 'itil.release.empty_state.title',
      desc: 'itil.release.empty_state.desc',
      img: 'itil/release-empty-state.svg',
      cta: {
        type: 'button',
        url: '/itil/releases/new',
        text: 'itil.release.empty_state.cta',
      },
    }
    return config
  end
end
