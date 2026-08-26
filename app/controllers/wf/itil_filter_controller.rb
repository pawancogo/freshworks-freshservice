class Wf::ItilFilterController < Wf::FilterController

	def index
    view_filters = scoper.send("my_#{mod}_filters",current_user)
    index_process(view_filters)
  end
  
  def update_filter
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-110947 - Currently we are not filtering user access properly, created bug
    wf_filter = current_account.user_accesses.filter_accesses.find_by(accessible_id: params[:id])
    wf_filter = update_filter_process(wf_filter)
    render :partial => "save_filter",  :locals => { :redirect_path => send("itil_#{mod.singularize.downcase}_filter_view_custom_path", wf_filter.key) }
  end
  
  def save_filter
    params.delete(:wf_id)
    params[:visibility][:user_id] = current_user.id
    unless privilege?(:manage_agents)
      params[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      params[:visibility][:group_id] = nil
    end
    wf_filter = Itil::Filters.const_get("Custom#{mod}Filter").deserialize_from_params(params)
    wf_filter =  save_filter_process(wf_filter)
    render :partial => "save_filter",  :locals => { :redirect_path => send("itil_#{mod.singularize.downcase}_filter_view_custom_path", wf_filter.key) }
  end

  def delete_filter
     if @wf_filter
       @wf_filter.destroy
       flash[:notice] = t("flash.filter.delete_success")
     end
    redirect_to send("itil_#{mod.pluralize.downcase}_path")
  end

  protected

  def scoper
  	current_account.send("#{mod.downcase}_filters")
  end

  def mod
  	params[:mod]
  end
 
end