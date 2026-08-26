module ProjectsHelper
	include Project::TasksHelper

	PROJECT_SELECTORS = {
			:all => 'project.list_views.all',
			:my_projects => 'project.list_views.my_projects',
			:completed => 'project.list_views.completed',
			:archived => 'project.list_views.archived'
	}

	def filter_list
		filter = PROJECT_SELECTORS.include?(params[:filter_name].to_s.to_sym) ? params[:filter_name] : 'all'
		PROJECT_SELECTORS.map do |k, v| 
			#fd_menu_link(I18n.t(v), "/projects/filter/#{k}", filter == k.to_s)
			link_to(I18n.t(v), "/projects/filter/#{k}", {:id => k.to_s, :class => "#{ 'active' if k.to_s == filter }"})
		end
	end

	def render_unescaped_html(title)
		CGI.unescapeHTML(title)
	end

	def current_filter_text
		I18n.t(PROJECT_SELECTORS[params[:filter_name].to_s.to_sym] || PROJECT_SELECTORS[:all])
	end

	def date_time_parse _date, _format=nil
		return if !_date
		parsed = DateTime.parse(_date.to_s)
		_format ? parsed.strftime(_format) : parsed
	end

	def date_diff(_start, _end)
		(date_time_parse(_end) - date_time_parse(_start)).to_f.round
	end

	# Project summary page tabs
	def project_tabs
		tabs =[
				['tasks', t('project.summary.tabs.tasks'), 0, view_tab_project_path(:tab_type => 'tasks', :id => @project['display_id'])],
				['associations', t('project.summary.tabs.associations'), 0, view_tab_project_path(:tab_type => 'associations', :id => @project['display_id'])],
				['project-activity', t('project.summary.tabs.activity'), 0, view_tab_project_path(:tab_type => 'activity', :id => @project['display_id'])]
		]
		ul(
				tabs.map { |tab|
					next if !tab[3].nil? && !tab[3]
					(link_to (tab[1]).html_safe, "##{tab[0]}", "data-remote-load" => tab[3], :id => "#{tab[0]}Tab", :class => "") + "<div class='indicator fadeIn'></div>".html_safe
				},
				{
						:id => "summary-list",
						:class => "tabs",
						"data-tabs" => "tabs"
				}
		).to_s
	end

	# Input : Hierarchy tree represented as nested hash
	# Output: Hash with DOM elements attached
	def task_tree(hashArg, isSubTree = false)
		arrayArg = [];
		hashArg.each do |key, val|
			this_node = {
					:data => !isSubTree ? get_task_item_template(key) : get_task_sub_tree_item_template(key),
					:metadata => {
							:id => key['id'],
							:level => ([key['root_id'], key['parent_id']].compact.uniq).count,
							:status => key['status'],
							:owner_id => key['owner_id'],
							:name => key['title'],
							:start_date => key['start_date'],
							:end_date => key['due_date'],
							:display_id => key['display_id']
					},
					:children => task_tree(val, isSubTree)
			}
			arrayArg << this_node
		end
		arrayArg
	end

	def get_task_item_template(task)
		render_to_string(:partial => "/projects/task_tree_item", :object => task, :as => :task)
	end

	def get_task_sub_tree_item_template(task)
		render_to_string(:partial => "/projects/sidepane_task_tree_item", :object => task, :as => :task)
	end

end