module Itil::ProbChangeRelFilterMethods
  include CommonFilterMethods
  
	def can_manage? view
    return false unless view[:id].is_a? Numeric
    current_user.is_admin? or view[:user_id] == current_user.id
  end

  def default_view_settings(selected, dynamic_view, show_max)
  	top_views_array = [].concat(split_and_arrange_views(dynamic_view)).concat(default_views)
      selected_item =  top_views_array.select { |v| v[:id].to_s == selected.to_s }.first

      if selected_item.blank?
        selected_from_default = (selected.blank? || !selected.is_a?(String)) ? nil : ("#{mod.classify}::Filter".constantize).selector_names.select { |v| v.first == selected.to_sym }
        selected_item = selected_from_default.blank? ? 
                        (default_views.first) :
                        (selected_from_default.map { |i| { :id => i[0], :name => i[1], :default  =>  true} }.first)
      end
      (content_tag(:button, heading() +
                   drop_down_views(top_views_array, selected_item, "leftViewMenu", (selected.blank? or params[:unsaved_view])).to_s,
                   :class => "nav-trigger", "menuId" => '#leftViewMenu', "data-searchable" => true) +
                   controls_on_privilege(selected_item, (selected_item[:default]))).html_safe
  end

  def heading
    ("<i class='ficon ficon-sr_paragraph'></i><h4 class='current_page_lead'><span>" + t("header.tabs.#{@selected_tab.to_s}") + " - </span></h4>").html_safe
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
    view[:default] ? send("itil_#{mod.singularize}_filter_default_path", view[:id]) : send("itil_#{mod.singularize}_filter_view_custom_path", view[:id])
  end

  def filter_parallel_path view
    send("common_filter_options_itil_#{mod}_path",{(view[:default] ? 'filter_name' : 'filter_key') => view[:id]})
  end

  def save_as_link view
    link_to(link_title("saveas"), send("custom_view_save_itil_#{mod}_path", {:operation => "save_as"}), 
                                    filter_dialog_params.merge({
                                    :class => "hide", :id => "save_as_filter",
                                    :"data-title" => t("tickets_filter.saveas_tooltip").html_safe
                                  }))
  end

  def edit_link view
    link_to(link_title("edit"), send("custom_view_save_itil_#{mod}_path",{:operation => 'edit'}), 
                                  filter_dialog_params.merge({
                                  :id => "edit_filter", 
                                  :"data-title" => t("tickets_filter.edit_tooltip").html_safe
                                }))
  end

  def delete_link view
    link_to(link_title('delete'), { controller: "wf/itil_filter", action: "delete_filter", id: view[:id], 
      mod: "#{mod.singularize}" }, data: { confirm: t("wf.filter.view.delete").html_safe }, id: 'delete_filter', method: :delete)
  end

  def namespace
    :itil
  end
end