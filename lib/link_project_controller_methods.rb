module LinkProjectControllerMethods

	def load_detach
    render :partial => "itil/shared/detach_module", :locals => { :destination => destination_path(params[:type]), :item => get_item }
	end

  item_hash = {:incidents => "tickets", :changes => "itil_changes"}
  find_by = {:itil_tickets => "ticket_id" , :itil_changes => "id" }

  %w(incidents changes).each do |mod|
    module_item = "#{'itil_' if item_hash[mod.to_sym].exclude?("itil_")}#{item_hash[mod.to_sym]}"
    
    define_method("list_#{mod}") do |arg=nil|
      @items = current_account.send(item_hash[mod.to_sym]).permissible(current_user).visible.send("#{mod}_for_project").includes("#{item_hash[mod.to_sym].gsub("itil_","").singularize}_status".to_sym)
      render :partial => "itil/shared/link_module", :locals => { :mod => mod.singularize ,:multiple => true, :filter_string => "#{mod}_for_project",
      :items => @items, :destination =>  send("link_#{mod.singularize}_project_path", params[:id]) }
    end

    define_method("link_#{mod.singularize}") do |arg=nil|
      @project.symbolize_keys!
      current_account.send(module_item).where(find_by[module_item.to_sym] => params[:itil_item]).each do |item|
        item.project = @project
        item.link_project(@project[:id])
      end
      redirect_path(@project[:display_id])
    end

    define_method("unlink_#{mod.singularize}") do |arg=nil|
      @project.symbolize_keys!
      current_account.send(module_item).where(find_by[module_item.to_sym] => params[:module_id]).each do |item|
        item.project = @project
        item.unlink_project
      end
      redirect_path(@project[:display_id])
    end
  end

  def attach_ci
    item_ids = params[:project][:requests_attributes][:request_ids]
    associated_ids = current_account.config_items.of_project(@project['id']).map(&:id)

    req_ids = item_ids - associated_ids
    current_account.config_items.permissible(current_user).where(id: req_ids).each {
        |item| item.cmdb_requests.create(:requestable_type => "Project", :requestable_id => @project['id'])
      }
		render :json => { :status => true }
	end

  def get_project # based on the project id
    @project = soa_response["object"]
    render :json => @project if params[:trigger] == 'sidebar'
  end

  def get_projects
    render :json => soa_response if params[:trigger] == 'cmdb_request'
  end

  private

    def get_item
      module_type = params[:type] == "incident" ? "tickets" : "itil_#{params[:type].pluralize}"
      current_account.send(module_type).find_by!(display_id: params[:module_id])
    end

    def load_project # based on project display id
      @project = ServiceHelpers::ServiceHandler.make_adhoc_call(project_path(:id => params[:id]), "GET", {:account => current_account, :user => current_user, :shard => env['SHARD'].shard_name})
    end

    def destination_path type #Type is either incident or change
      send("unlink_#{type}_project_path", @project['display_id'])
    end

    def redirect_path project_id =nil
      redirect_to project_path(:id => project_id, :anchor => "associations")
    end

    def whitelist_requests
  		proj_request = params[:project][:requests_attributes]
  		render :json => {errors: "Association not allowed"} and return if "item" != proj_request[:type]
  		params[:project][:requests_attributes][:request_ids] = filter_invalid("config_items")
  		render :json => {errors: "No Data to associate"} and return if params[:project][:requests_attributes][:request_ids].blank?
  		params[:project][:requests_attributes][:type] = "Cmdb::ConfigItem"
  	end
  
end