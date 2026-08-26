module Itil::AnnouncementsHelper
	def manage_announcements?(announcement)
		privilege?(:create_announcements) || privilege?(:edit_announcements, announcement, true) || privilege?(:manage_announcements, announcement, true)
	end

	def edit_announcements?(announcement)
		privilege?(:edit_announcements, announcement) || privilege?(:manage_announcements, announcement, true)
	end

	def icons_for_index(announcement)
		return_html = announcement.scheduled? ? "<i class='icon-clock tooltip' title ='#{t("announcement.index.scheduled")}'></i>" : ""
		return_html << "<i class='ficon-group-2 tooltip' title ='#{msp_content_change("announcement.index.grouped")}'></i>" if announcement.group_visible?
		return_html.html_safe
	end

	def dropdown_list
		return_html = link_to( t("announcement.filters.#{@state}"), "#", {:id => "announcements_dropdown", 
					:class => "admin-title dropdown-toggle drop-right", "role" => "button", "data-toggle" => "dropdown"})

		return_html += content_tag :ul, {"role" => "menu", "aria-labelledby" => "sorting_dropdown_list", 
			"id" => "sorting_dropdown_list", :class => "dropdown-menu"} do
			Itil::Announcement::FILTERS.collect {|item| content_tag(:li, link_to(t("announcement.filters.#{item}"), 
				{:state => "#{item}"}, :title => t("announcement.filters.#{item}")))}.join.html_safe
		end

		content_tag :div, return_html.html_safe, :class => "dropdown announcement mb15"
	end

	def show_visibility_tags(announcement)
		return_html = ""
		if announcement.group_visible?
            announcement.requester_groups.select(:name).each do |g|
            	return_html << content_tag(:span, g.name, :class => "ficon-group tag")
            end
            announcement.departments.select(:name).each do |d|
            	return_html << content_tag(:span, d.name, :class => "ficon-departments tag")
            end
        else
        	return_html << content_tag(:span, t('announcement.visibility.all_agents'), :class => "ficon-agent tag")
        end
        return_html.html_safe
	end

	def announcement_description_for_index(announcement)
		return_html = ""
		return_html << t("announcement.posted_at", :post_time => time_ago_in_words(announcement.created_at), :user_link => link_to_user(announcement.replied_by_user))
		
		return_html << "  |  #{pluralize(announcement.reply_count, t('announcement.comment'), t('announcement.comments'))},  " + t("announcement.last_reply", :post_time => 
			time_ago_in_words(announcement.last_post.created_at), :user_link => link_to_user(announcement.replied_by_user) ) unless announcement.new?

		return_html << content_tag(:span, link_to("", itil_announcement_path(id: announcement.id, page: params[:page], count: @count, state: @state), class: "icon-trash delete_announcement tooltip",
				title: t('delete')), class: "pull-right") if privilege?(:delete_announcements, announcement, true)

		return_html << content_tag(:span, link_to("", edit_itil_announcement_path(announcement), :title => t('edit'), 
				:class => "icon-pencil-3 tooltip"), :class => "pull-right mr10") if edit_announcements?(announcement)
		
		content_tag :div, return_html.html_safe, :class => "info_data"
	end

	def construct_visibility_options(visible_states_hash, selected)
		data = []
	    visible_states_hash.each do |key, value|
			html = ""
	        html << "<div data-value=#{value}>"
	        html << "	<h4 title='#{I18n.t("announcement.visibility.#{key.to_s}")}' >" + I18n.t("announcement.visibility.#{key.to_s}") + "</h4>"
	        html << "	<div title='#{msp_content_change('announcement.visibility.' + key.to_s + '_desc')}' class='subtext'>" + msp_content_change('announcement.visibility.' + key.to_s + '_desc') + "</div>"
	        html << "</div>"
	        data.push({ id: value, text: html })
	    end
    	data
	end
end