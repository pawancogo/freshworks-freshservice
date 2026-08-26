module Itil::Search::ProjectResultJson
  include ActionView::Helpers::TextHelper

  def project_json(project, id)
    human_display_id = "#{project['human_display_id']}"
    title = h(truncate(project['title'], length: 250))
    return { result_type: 'project', content: %{#{title} (##{human_display_id})}, path: project_path(project['display_id']) } if @suggest
    {
      id: id,
      result_type: 'project',
      avatar_url: "",
      project_path: project_path(project['display_id']),
      title: project["title"],
      project_info: "search.project.search_info",
      project_status_label: t("search.project.project_status_label"),
      project_status: ProjectConstants::translate_status_name(project['status']),
      status: project['status'],
      project_display_id: human_display_id,
      display_id: project['display_id'], # can we change to only display_id?
      description: project["description"].blank? ? "" : project["description"],
      owner_label: t("search.project.owner_label"),
      owner: project["owner_id"],
      user: project["user_id"]
    }
  end

  def project_v2_json(skip_avatar = false)
    @result_json    ||= { :results => [] }
    array = @result_set['object']
    if @suggest
      @result_json[:results] << { :heading => false }
      array.each_with_index do |project, ind| 
        break if ind == @size
        @result_json[:results] << send(:project_suggest_json, project["title"], project_path(project['display_id']) ) if project
      end
      @result_json[:results] << { total: @result_set['total_entries'], result_type: 'view_all'.freeze, module_url: "/search/#{params[:action]}", term: @search_key, module_type: 'project' } unless array.blank?
    else
      array.each_with_index do |project|
        @result_json[:results] << send(:project_json, project, project["id"]) if project
      end
      unless skip_avatar
        user_arr = []
        array.each do |proj|
          user_arr << proj["user_id"]
          user_arr << proj["owner_id"]
        end
        load_users(user_arr)
      end
    end
    return @result_json[:results] if @size.nil?
    @result_json[:current_page] = @result_set['current_page']
    @total_pages                = (@result_set['total_entries'].to_f / (@size)).ceil
    @result_json[:total_pages]  = @total_pages 
    @search_results             = (@search_results.presence || []) + array
    @result_json[:results]
  end

    # searching a project from tkt/change details page
    def process_project_results
      @µservice_results = @result_set.instance_variable_get(:@response)["hits"]["hits"].select{ |elem| elem["_type"] == "project" }
      @result_set.instance_variable_get(:@response)["hits"]["hits"] -= @µservice_results

      @results ||= {}
      @result_json ||= {}
      (@µservice_results || []).each { |es_obj| process_result("Project", es_obj) }
    end

    #klass = "Project"
    def process_result klass, hit
      @results[klass] ||= []
      @results[klass] << hit
      @result_json[:results] ||= []
      @result_json[:results] << send(%{#{klass.downcase}_json}, hit["_source"]["project"], hit["_id"] )
    end

    #project µservice
    def parse_results
      return if @results.blank? || @results["Project"].blank?
      user_arr = []
      @results["Project"].each do |proj|
        project = proj["_source"]["project"]
        user_arr << project["user_id"]
        user_arr << project["owner_id"]
      end
      load_users(user_arr)
    end

  def load_users(user_arr)
    users = current_account.all_users.includes(:avatar).where(id: user_arr.compact.uniq)
    user_hash = users.map { |u| [u.id,u] }.to_h
    @result_json[:results].each do |proj|
      next if proj[:result_type] && proj[:result_type] != "project"
      proj = append_user_details proj, user_hash
    end
  end

  def append_user_details proj, user_hash
    owner = user_hash[proj[:owner]]
    user = user_hash[proj[:user]]
    proj[:owner] = owner.try(:name)
    proj[:project_info] = t(proj[:project_info],:requested_by => user.try(:name))
    proj[:avatar_url] = user_avatar_url(user_hash[proj[:user]])
    proj.delete :user
    proj
  end

  def project_suggest_json content, path
    {
      :result_type => "project",
      :content => content,
      :path => path
    }
  end
end