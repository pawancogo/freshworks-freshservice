module Asset::AssetFilterMethods
	include CommonFilterMethods #common methods have been moved in this file and also used by Itil.

	LINKS = {
		:save => {:icon => "save", :id => "save_filter_option", :className => "hide"},
		:cancel => {:icon => "cancel", :id => "cancel_asset_filter", :className => "hide"},
		:save_as => {:icon => "saveas", :id => "save_as_filter_option", :className => "hide"},
		edit: {icon: 'edit', id: 'edit_filter'},
		delete: {icon: 'delete', id: 'delete_filter'}
	}

	def default_filter_view
		if Account.current.advanced_cloud_hierarchy_migration? && !current_account.itam_cloud_compute_old?
			 Cmdb::CmdbHelper::DEFAULT_VIEWS_NEW
		else
			 Cmdb::CmdbHelper::DEFAULT_VIEWS
		end
	end

	def top_views(selected = "all_assets", dynamic_view = [], skip_heading)
		default_views = []
		default_filter_view.each do |filter, label, ref_id|
			next if ref_id.present? && get_ci_type_from_cache(ref_id).disabled
			filter_name = (filter.to_s == "trash".freeze) ? label : ci_type_to_asset_type(label.dup)
			default_views << {:id => filter, :name => I18n.t(filter_name).html_safe, :default => true, :ci_type_id => get_ci_type_from_cache(ref_id).try(:id) || "",
								:visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]}
		end
		top_views_array = split_and_arrange_views(dynamic_view).concat(default_views)
		selected_item = top_views_array.detect { |v| v[:id].to_s == selected.to_s }
    selected_item = default_views.first if selected_item.blank?
    if skip_heading == true
		top_view_html = drop_down_views(top_views_array, selected_item, "leftViewMenu", (selected.blank? or params[:unsaved_view])).to_s
    else
		trigger_btn = content_tag(:button, heading(), "class" => "nav-trigger", "menuId" => "#leftViewMenu", "data-searchable" => true)
		top_view_html = content_tag(:div,
			trigger_btn +
			drop_down_views(top_views_array, selected_item, "leftViewMenu", (selected.blank? or params[:unsaved_view])).to_s +
			controls_on_privilege(selected_item, (selected_item[:default])
		), "class" => "asset_views_dropdown_wrapper")
    end
    top_view_html
	end

	def heading
		("<i class='ficon ficon-sr_paragraph'></i><h4 class='current_page_lead'><span>" + t("header.tabs.#{@selected_tab.to_s}") + " - </span></h4>").html_safe
	end

	def can_manage? view
		return false unless view[:id].is_a? Numeric
		privilege?(:manage_configuration_settings) or view[:user_id] == current_user.id
	end

	def drop_down_views(viewlist, selected_item, menuid = "leftViewMenu", unsaved_view=false)
		extra_class = ""
		extra_class = "unsaved" if (unsaved_view == true)
		unless viewlist.empty?
			selected_name = strip_tags(selected_item[:name]).html_safe
			tooltip_title = ""
			tooltip_title = selected_name if selected_name.length > 45
			more_menu_drop = content_tag(:div, (content_tag(:div, (link_to selected_name, cmdb_items_path, {
			    :class => "#{extra_class} ellipsis tooltip nav-trigger",
			    :"data-filter" => selected_item[:id],
				:"data-filter-name" => selected_name,
			    :id => "active_filter",
			    "data-ellipsis" => true,
			    "data-original-title" => tooltip_title,
				"menuId" => "#leftViewMenu",
			} ), class: "link-item" ) +
			content_tag(:div, content_tag(:div, viewlist.map { |s| view_links(s, "", (s[:id].to_s == selected_item[:id].to_s)) }.join.html_safe, :class => "contents", "data-menu-active-skip" => true), :class => "fd-menu", :id => menuid, "data-animation-delay" => 300) +
			content_tag(:span, "*", class: "hide unsaved_star")), id: "asset_views_dropdown")
		end
		more_menu_drop.html_safe
	end

	def view_links( view, cls = "", selected = false )
		active_class = ""
		active_class = "active" if selected
		unless(view[:id] == :freshdesk_view_seperator)
	      link_to( ((content_tag(:span, "", :class => "icon ticksymbol") if selected).to_s + strip_tags(view[:name]).html_safe).html_safe,
	                  "javascript:void(0)",
	                  :"data-ellipsis" => 'true',
	                  :class => "asset_list_view #{active_class}",
	                  :rel => view[:default] ? "default_filter" : "" ,
	                  :"data-filter" => view[:id],
	                  :"data-is_manageable" => can_manage?(view),
	                  :"data-ci_type_id" => view[:ci_type_id],
	                  :"data-visibility" => view[:visibility]
	              )
	    else
	      content_tag(:span, "", :class => "seperator")
	    end
	end


	def link_title link_type
	    content_tag(:i, "", {
	                      :title => t("tickets_filter.#{link_type}_tooltip"),
	                      :class => "ticket-view-#{link_type} tooltip",
	                    }).html_safe
	  end

	# Show appropriate links for User created views and default views
	def controls_on_privilege view, default=true
		control_links = ""
		LINKS.each do |key, value|
			control_links << generate_link(value)
		end
		(content_tag :div, control_links.html_safe, :id => "view_manage_links").html_safe

	end

	def generate_link link_info
		link_to(link_title(link_info[:icon]), 'javascript:void(0)', :class => link_info[:className],
								:id => link_info[:id])
	end

end
