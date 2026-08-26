module CommonFilterMethods

	ORDER = {
    :defaults => [:save_as, :cancel],
    :userdefined_views => [:save, :cancel, :save_as, :edit, :delete ],
  }

	# Get User created views and default views from dynamic views
  def split_and_arrange_views dynamic_view
    editable_views, uneditable_views = split_views(dynamic_view)
    reordered_view(editable_views, uneditable_views)
  end

  def split_views(dynamic_view)
    editable_views, uneditable_views = [], []
    dynamic_view.each { |view| (can_manage?(view) ? editable_views : uneditable_views) << view }
    return editable_views, uneditable_views
  end

  # Get the ordering of links for User created views and default views
  def order_of view, default
    (default || !can_manage?(view)) ? ORDER[:defaults] : ORDER[:userdefined_views]
  end

  def filter_dialog_params
    {
      :rel => "freshdialog", 
      :"data-target" => "#filter_div",
      :"data-width" => "525px",
      :"data-submit-label" => t("save").html_safe,
      :"data-close-label" => t("cancel").html_safe,
      :"data-submit-loading" => t("saving").html_safe
    }
  end

  # Add a divider between User created views and default views
  def reordered_view editable_views, uneditable_views
    unless editable_views.empty?
      editable_views.concat([{ :id => :freshdesk_view_seperator }]).concat(uneditable_views)
    else
      uneditable_views
    end
  end

  def view_menu_links( view, cls = "", selected = false )
    unless(view[:id] == :freshdesk_view_seperator)
      link_to( ((content_tag(:span, "", :class => "icon ticksymbol") if selected).to_s + strip_tags(view[:name]).html_safe).html_safe, 
                  filter_path(view),
                  :class => "#{selected ? 'active' : ''} #{cls}", 
                  :rel => view[:default] ? "default_filter" : "" , 
                  :"data-pjax" => "#body-container", 
                  :"data-parallel-url" => filter_parallel_path(view),
                  :"data-parallel-placeholder" => "#ticket-leftFilter"
              )
    else
      content_tag(:span, "", :class => "seperator")
    end  
  end

  def link_title link_type
    content_tag(:i, "", { 
                      :title => t("tickets_filter.#{link_type}_tooltip"), 
                      :class => "ticket-view-#{link_type} tooltip", 
                      :"data-placement" => "below" 
                    }).html_safe
  end

  # Show appropriate links for User created views and default views
  def controls_on_privilege view, default=true
    control_links = ""
    order_of(view, default).each do |link_method|
      control_links << send("#{link_method}_link", view)
    end

    (content_tag :div, control_links.html_safe, :id => "view_manage_links").html_safe
  end

  def save_link view
    link_to(link_title('save'), '#', :class => "hide", :id => "save_filter")
  end

  def cancel_link view
    unless params[:report_type].blank?
      view = current_filter
    end
    link_to(link_title('cancel'), filter_path(view), 
                                :class => "hide", :id => "cancel_filter",
                                :"data-parallel-placeholder" => "#ticket-leftFilter", 
                                :"data-parallel-url" => filter_parallel_path(view), 
                                :"data-pjax" => "#body-container"
                              )
  end
end