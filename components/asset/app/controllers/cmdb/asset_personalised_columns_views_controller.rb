class Cmdb::AssetPersonalisedColumnsViewsController < ApplicationController
  include Asset::AssetFilter
  include Asset::AssetFilterConcern
  include Asset::AssetPersonalisedColumnsHelper

  before_action { |c| c.requires_feature :cmdb }
  before_action :handle_unsaved_view, only: [:save, :show]
  before_action :ensure_columns_count, only: :save
  before_action :load_ci_type, only: :show
  before_action :init_view
  before_action :cache_filter_data, only: :save

  def save
    render :json => ({success:true, message:I18n.t('asset_filter.save_view.success')}) and return if params[:unsaved] == "true"
  	if @view
      col_data = ({:columns => params[:selected_columns]} if params[:selected_columns].present?) || {}
      col_data.merge!({:sort => @view.data_set["sort"]}) if @view.data_set["sort"].present?
  	  @view.data_set = col_data
  	else
      build_view params[:selected_columns]
  	end
    render json: (@view.save ? {success:true, message:I18n.t('asset_filter.save_view.success')} : {success:false, message:I18n.t('asset_filter.save_view.failure', error_message:@view.errors.full_messages.to_sentence)})

  end

  def show
    if @view
      render :json => @view.columns_list(@ci_type)
    elsif @wf_filter
      build_view (@cached_filter_data ? @cached_filter_data[:selected_columns] : nil)
      res_data = @view.columns_list(@ci_type)
      render :json => res_data
    end
    
  end

  def save_sort
    if @view
      @view.persist_sort(params[:column_name],params[:order])
      render :json => @view.errors.present? ? {success:false, message:@view.errors.full_messages.to_sentence} : {success:true}
    elsif @wf_filter
      build_view and @view.persist_sort(params[:column_name],params[:order])
      render :json => @view.errors.present? ? {success:false, message:@view.errors.full_messages.to_sentence} : {success:true}
    end
  end

  private

    def init_view
      filter_name = params[:id]
      if filter_name && filter_name.integer?
        @wf_filter = current_account.asset_filters.find_by(id: params[:id])
      else
        @wf_filter = Cmdb::Filters::DefaultAssetFilter.find_by_name(filter_name)
      end
      if @wf_filter.nil? || (@wf_filter.respond_to?(:has_permission?) && !@wf_filter.has_permission?(User.current))
        flash[:error] = I18n.t('asset_filter.no_filter') # required when redirected to all assets page
        render :json => {success:false,message:I18n.t('asset_filter.no_filter')} and return
      end
  	  @view = @wf_filter.current_user_view if load_saved_view?
  	end

    def load_ci_type
      @ci_type = Cmdb::CiType.find_from_cache({id: params[:ci_type_id]}, true)
    end

    def ensure_columns_count
      # restricting to select only 10 columns + name
      params[:selected_columns] = params[:selected_columns].select{|k,v| v.to_i < 12} if params[:selected_columns].size > 11
    end

    def load_saved_view?
      (params[:ci_type_changed] == "false" && params[:is_custom_column] == "false") || (@action.eql? :save_sort)
    end

    def handle_unsaved_view
      if params[:is_custom_column] == "true"
        get_cached_filter_data
        if @cached_filter_data.empty?
          reset_asset_data
          render :json => { :reset => true }.to_json
        end
      end
    end
end
