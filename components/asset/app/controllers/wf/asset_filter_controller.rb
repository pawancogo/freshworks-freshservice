class Wf::AssetFilterController < Wf::FilterController

  include Cmdb::CmdbHelper
  include Asset::AssetFilter
  include Asset::AssetFilterConcern
  include Asset::AssetPersonalisedColumnsHelper

  before_action { |c| c.requires_feature :cmdb }
  before_action :handle_unsaved_view, only: [:update_filter, :save_filter]
  def update_filter
    if @wf_filter
      update_filter_process
      if params[:unsaved] == "true"
        @view = @wf_filter.current_user_view
        if params[:is_custom_column] == "true"
          @view.data_set = {:columns => @cached_filter_data[:selected_columns] || Hash[all_assets_column_list.map{|k,f| [k,f[:position].to_s] if f[:selected]}.compact]} 
        elsif params[:ci_type_changed] == "true"
          @view.data_set = {:columns => Hash[all_assets_column_list.map{|k,f| [k,f[:position].to_s] if f[:selected]}.compact] }
        end
        @view.save if @view
      end
      @selected_view = @wf_filter.key unless @error_msg
      render :partial => "reload_asset_views"
    else
      render :partial => "reload_page", :locals => { :redirect_path => cmdb_items_path }
    end
  end
  
  def save_filter
    params.delete(:wf_id)
    params[:visibility][:user_id] = current_user.id
    unless privilege?(:manage_configuration_settings)
      params[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      params[:visibility][:group_id] = nil
    end
    @wf_filter = current_account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME).deserialize_from_params(params)
    @wf_filter =  save_filter_process(@wf_filter)
    if params[:unsaved] == "true"
      build_view @cached_filter_data[:selected_columns] if params[:is_custom_column] == "true"
      build_view if params[:ci_type_changed] == "true"
    end
    unless @view
      # This case comes when trying to create a view without making any column customization.
      # load_parent_filter method will get column info from the source view. This info set will be used as columns for new view.
      parent_filter_view = load_parent_filter.current_user_view
      build_view(parent_filter_view ? parent_filter_view.data_set["columns"] : nil)
    end
    unless @error_msg
      @selected_view = @wf_filter.key 
      @view.save
    end
    render :partial => "reload_asset_views"
  end

  def delete_filter
     if @wf_filter
      @wf_filter.destroy
      @success_msg = t("flash.filter.delete_success")
      @selected_view = "all_assets"
      render :partial => "reload_asset_views"
     else
      render :partial => "reload_page", :locals => { :redirect_path => cmdb_items_path }
     end
  end

  protected

  def scoper
  	current_account.asset_filters
  end

  def save_filter_process(wf_filter)
    wf_filter.account_id = current_account.id
    assign_filter_values(wf_filter)
  end

  def update_filter_process
    unless params[:edit_form].blank?
      params[:data_hash] = @wf_filter.data[:data_hash].to_json
    end
    @wf_filter.deserialize_from_params(params)
    assign_filter_values(@wf_filter)
  end

  private

  def check_for_errors_and_save filter, succ_msg
    filter.validate!
    err_str = ""
    if filter.errors?
      filter.errors.each do |name,value|
        err_str << "#{name}  #{value} <br />"  
      end
      @error_msg = err_str unless err_str.empty?
    else  
      filter.save
      @success_msg = succ_msg
    end
    filter
  end

  def assign_filter_values filter
    filter.visibility = params[:visibility]
    check_for_errors_and_save(filter, t(:'flash.filter.save_success'))
    filter.key = filter.id.to_s
    filter
  end

  def chk_usr_permission
    @wf_filter = scoper.find_by(id: params[:id])
    if @wf_filter and @wf_filter.accessible.user_id != current_user.id and !privilege?(:manage_configuration_settings)
      flash[:notice] =  t(:'flash.general.access_denied')
      redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  def load_parent_filter
    filter_name = params[:filter_id]
    if filter_name && filter_name.integer?
      @filter = scoper_user_filters.find {|f| f.id == filter_name.to_i }
    elsif filter_name.present?
      @filter = Cmdb::Filters::DefaultAssetFilter.find_by_name(filter_name)
    else
      @filter = Cmdb::Filters::DefaultAssetFilter.find_by_name("assets_by_type")
    end
  end

  def handle_unsaved_view
    if params[:is_custom_column] == "true"
      get_cached_filter_data
      if @cached_filter_data.empty?
        reset_asset_data
        render :partial => "reload_page", :locals => { :redirect_path => cmdb_items_path }
      end
    end
  end
end
