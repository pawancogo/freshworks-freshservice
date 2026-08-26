# frozen_string_literal: true
module Ticket::TicketFilterMethods

  include ::Ticket::TicketsFilter
  include CommonFilterMethods #common methods have been moved in this file and also used by Itil.
  
  def top_views(selected = "new_and_my_open", dynamic_view = [], show_max = 1)
    default_views = ::Ticket::TicketsFilter.default_and_featured_views
    top_views_array = [].concat(split_and_arrange_views(dynamic_view)).concat(default_views)
    selected_item = top_views_array.detect { |v| v[:id].to_s == selected.to_s }
    if selected_item.blank?
      selected_from_default = (selected.blank? ? nil : ::Ticket::TicketsFilter.selector_names.select { |v| v.first == selected.to_sym })
      unless params[:report_type].blank?
        selected_from_default = ::Ticket::TicketsFilter.selector_names.select { |v| v.first == :untitled_view }
      end
      selected_item = selected_from_default.blank? ? 
                      (default_views.first) :
                      (selected_from_default.map { |i| { :id => i[0], :name => i[1], :default  =>  true} }.first)
    end
    (content_tag(:button, heading() +
                 drop_down_views(top_views_array, selected_item, "leftViewMenu", (selected.blank? or params[:unsaved_view])).html_safe,
                 :class => "nav-trigger", "menuId" => '#leftViewMenu', "data-searchable" => true) +
                 controls_on_privilege(selected_item, (selected_item[:default]))).html_safe
  end

  def heading
    bc_text = t("header.tabs.#{@selected_tab.to_s}")
    bc_text = "#{bc_text} #{t("header.tabs.list")}" if @selected_tab == :tickets
    ("<i class='ficon ficon-sr_paragraph'></i><h4 class='current_page_lead'><span>" + bc_text + " - </span></h4>").html_safe
  end

  def can_manage? view
    return false unless view[:id].is_a? Numeric
    current_user.is_admin? or view[:user_id] == current_user.id
  end
  
  def drop_down_views(viewlist, selected_item, menuid = "leftViewMenu", unsaved_view=false)
    extra_class = ""
    extra_class = "unsaved" if unsaved_view
    unless viewlist.empty?
      selected_name = strip_tags(selected_item[:name]).html_safe
      tooltip_title = ""
      tooltip_title = selected_name if selected_name.length > 45
      more_menu_drop = 
      content_tag(:div, selected_name, {
            :class => "#{extra_class} tooltip ellipsis link-item",
            :id => "active_filter",
            "data-ellipsis" => true,
            "data-original-title" => tooltip_title
      }) +
      content_tag(:div, content_tag(:div, viewlist.map do |s|
                    view_menu_links(s, "", (s[:id].to_s == selected_item[:id].to_s)) end.join.html_safe ,
                                    :class => "contents", "data-menu-active-skip" => true),
                  :class => "fd-menu", :id => menuid, "data-animation-delay" => 300) +
      content_tag(:span, "*", class: "hide unsaved_star")
    end
    more_menu_drop.html_safe
  end

  def filter_path view
    view[:default] ? helpdesk_filter_view_default_path(view[:id]) : helpdesk_filter_view_custom_path(view[:id])
  end

  def filter_parallel_path view
    filter_options_helpdesk_tickets_path({
      (view[:default] ? 'filter_name' : 'filter_key') => view[:id]
    })
  end

  # Show appropriate links for User created views and default views
  def controls_on_privilege view, default=true
    control_links = +""
    order_of(view, default).each do |link_method|
      control_links << send("#{link_method}_link", view)
    end

    (content_tag :div, control_links.html_safe, :id => "view_manage_links").html_safe
  end

  # Get the ordering of links for User created views and default views
  def order_of view, default
    (default || !can_manage?(view)) ? ORDER[:defaults] : ORDER[:userdefined_views]
  end

  def save_link view
    link_to(link_title('save'), '#', :class => "hide", :id => "save_filter")
  end

  def cancel_link view
    unless params[:report_type].blank?
      view = current_filter
      view = {:default => view, :id => view} if view.is_a?(String)
    end
    link_to(link_title('cancel'), filter_path(view), 
                                :class => "hide", :id => "cancel_filter",
                                :"data-parallel-placeholder" => "#ticket-leftFilter", 
                                :"data-parallel-url" => filter_parallel_path(view), 
                                :"data-pjax" => "#body-container"
                              )
  end

  def save_as_link view
    link_to(link_title("saveas"), custom_view_save_helpdesk_tickets_path({:operation => "save_as"}), 
                                    filter_dialog_params.merge({
                                    :class => "hide", :id => "save_as_filter",
                                    :"data-title" => t("tickets_filter.saveas_tooltip").html_safe
                                  }))
  end

  def edit_link view
    link_to(link_title("edit"), custom_view_save_helpdesk_tickets_path({:operation => 'edit'}), 
                                  filter_dialog_params.merge({
                                  :id => "edit_filter", 
                                  :"data-title" => t("tickets_filter.edit_tooltip").html_safe
                                }))
  end

  def delete_link view
    link_to(link_title('delete'), {
                                :controller => "wf/filter", 
                                :action => "delete_filter", :id => view[:id]
                              }, { 
                                :id => 'delete_filter',
                                :method => :delete,
                                 data: { :confirm => t("wf.filter.view.delete").html_safe }
                              })
  end
  
  def filter_select( prompt = t('helpdesk.tickets.views.select'))    
    selector = select("select_view", "id", ::Ticket::TicketsFilter.selector_names.collect { |v| [v[1], helpdesk_filter_tickets_path(filter(v[0]))] },
              {:prompt => prompt}, { :class => "customSelect" })        
  end

  def filter(selector = nil)
    selector ||= current_selector
  end
  
  def filter_count(selector=nil, unresolved=false)
    filter = ::Ticket::TicketsFilter.filter_records(filter(selector), current_user, current_account.tickets.permissible(current_user))
    Sharding.run_on_replica do
      unresolved ? filter.unresolved.count : filter.count
    end
  end

  def current_filter
    stored_key = params[:filter_key] || params[:filter_name]
    return (stored_key ? stored_key : ((!cookies[:filter_name].blank?) ? cookies[:filter_name] : 'new_and_my_open'))
  end
  
  def current_wf_order
    return @cached_filter_data[:wf_order].to_sym if @cached_filter_data && !@cached_filter_data[:wf_order].blank?
    (params[:wf_order] ? params[:wf_order] : ( (!cookies[:wf_order].blank?) ? cookies[:wf_order] : DEFAULT_SORT )).to_sym
  end

  def current_wf_order_type 
    return @cached_filter_data[:wf_order_type].to_sym if @cached_filter_data && !@cached_filter_data[:wf_order_type].blank?
    # return @cached_filter_data[:wf_order_type].to_sym if @cached_filter_data && !@cached_filter_data[:wf_order_type].blank?
    (params[:wf_order_type] ? params[:wf_order_type] : ( (!cookies[:wf_order_type].blank?) ? cookies[:wf_order_type] : DEFAULT_SORT_ORDER )).to_sym
  end

  def current_selector
    current_filter#.reject { |f| CONTEXTS.include? f }
  end

  def filter_title(selector) # Possible dead code
    translate_selector_name(selector)
  end

  def current_filter_title # Possible dead code
    filter_title(current_selector)
  end
  
  def get_ticket_show_params(params, ticket_display_id) # Possible dead code
    filters = {:filters => params.clone}
    
    if filters[:filters].blank?
      show_params = {:id=>ticket_display_id}
    else  
      filters[:filters].delete("action")
      filters[:filters].delete("controller")
      filters[:filters].delete("page")
      show_params = filters.merge!({:id=>ticket_display_id})
    end
    show_params
  end

  def valid_filter_name? filter_key
    unless filter_key.blank?
      return true if TICKET_FILTERS_VALIDATE.include?(filter_key.to_sym) || current_account.ticket_filters.my_ticket_filters(current_user).map(&:id).include?(filter_key.to_i)
    end
    false
  end
  
end
