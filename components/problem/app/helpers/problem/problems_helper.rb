module Problem::ProblemsHelper

	# include Wf::HelperMethods
	include Problem::Filter
	include Itil::NoteActions
	include Itil::ItilHelperMethods
	include Ticket::TicketFilterMethods
	include Itil::ProbChangeRelFilterMethods

	PROBLEMS_TAB_WHITELIST = ["#notes", "#tasks", "#incidents", "#ci", "#activity", "#add_note", "#add_task", "#associations"]

	def problem_tabs
		activity_url = current_account.problem_activities_to_central? ? "" : view_tab_itil_problem_path(tab_type: 'activity', id: @item.display_id)
		tabs = [['notes', t('itil.tab_section.notes'), @item.notes.visible.size, "icon-pencil", view_tab_itil_problem_path(tab_type: 'notes', id: @item.display_id)],
					 ['tasks', t('itil.tab_section.tasks'), @item.itil_tasks.exclude_archived_ws.size, "icon-signup", view_tab_itil_problem_path(tab_type: 'tasks', id: @item.display_id)],
					 ['activity', t('itil.tab_section.activity'), current_account.problem_activities_to_central? ? 0 : @item.activities.size, "icon-busy", activity_url]
		]

		if current_account.features_included?(:cmdb)
			tabs.insert(2 , ['ci', t(ci_type_to_asset_type('itil.tab_section.cis')), @item.config_items.exclude_archived_ws.size, "icon-cube", view_tab_itil_problem_path(tab_type: 'ci', id: @item.display_id)])
		end
		tabs.insert(3, ['associations' , t('js_translations.freshrelease.associations'), get_problem_association_count, "", view_tab_itil_problem_path(:tab_type => 'associations', :id => @item.display_id)]) 

		ul(tabs.map { |t|
			next if !t[4].nil? && !t[4]
			link_to (t[1] + (content_tag :span, "(#{t[2]})", :class => "#{ t[2] == 0 ? 'hide' : ''}", :id => "#{t[0]}Count")).html_safe,
							"##{t[0]}",
							"data-remote-load" => t[4], :id => "#{t[0]}Tab",
							:class => "#{t[3]} btn"
		}, {:class => "tabs", "data-tabs" => "tabs"}).to_s

	end

	def show_pblm_association_tab?
		# add freshrelease chk too here
		freshrelease_check = is_freshrelease_enabled && associated_freshrelease_item_count(@item.display_id, "Itil::Problem")
		!@item.change.nil? || @item.list_incidents.visible.size > 0 || freshrelease_check
	end

	def subject_style(problem)
		return "new"
	end

	def filter_list
		list = Problem::Filter.selector_names.map do |s|
			name = s[1].clone
			fd_menu_link(name, "/itil/problems/filter/#{s[0].to_s}", current_filter == s[0].to_s)
		end

	end

	def current_filter
		stored_key = params[:filter_key] || params[:filter_name]
		stored_key ? stored_key : (!cookies[:problems_filter_name].blank? ? cookies[:problems_filter_name] : "my_open")
	end

	def current_wf_order
		(params[:wf_order] ? params[:wf_order] : 
			((!cookies[:problem_wf_order].blank?) ? cookies[:problem_wf_order] : "created_at")).to_sym
	end

	def current_wf_order_type
		(params[:wf_order_type] ? params[:wf_order_type] : 
			((!cookies[:problem_wf_order_type].blank?) ? cookies[:problem_wf_order_type] : "desc")).to_sym
	end


	def cookie_sort
		"#{current_wf_order} #{current_wf_order_type}"
	end


	def current_selector_name
		translate_selector_name(current_filter.to_sym)
	end

	def get_token(value)
		Itil::ProblemConstants::SOLUTION_KEYS_BY_TOKEN[value]
	end

	def problem_pagination_html(options, full_pagination=false)
		itil_pagination_html("/itil/problems", options, full_pagination)
	end

	def manage_problems?
		privilege?(:create_problems) || privilege?(:edit_problems) || privilege?(:manage_problems)
	end

	def top_views(selected = "my_open", dynamic_view = [], show_max = 1)
		default_view_settings(selected, dynamic_view, show_max)
	end

	def mod
		"problems"
	end

	def valid_filter_name? filter_key
	    unless filter_key.blank?
	      return true if Itil::Filters::CustomProblemFilter.default_field_filters.key?(filter_key.to_sym) || current_account.problem_filters.my_filters(current_user, :problem).map(&:id).include?(filter_key.to_i)
	    end
	    false
  	end
end
