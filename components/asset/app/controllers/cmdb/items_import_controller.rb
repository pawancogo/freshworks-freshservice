class Cmdb::ItemsImportController < ApplicationController

  include Demo::RestrictActions
	include Itil::RedisKeys
	include Itil::OthersRedis
	include ImportUtil
	include Asset::CiTypeToAssetType
	helper Cmdb::ItemsHelper

	before_action { |c| c.requires_feature :cmdb }
	before_action :load_redis_key, only: [ :create, :status_message ]
	before_action :fetch_import_status, only: [ :status_message ]
	before_action :load_items_import, only: [ :show_import ]
	before_action :set_selected_tab

	def show_import
		if @cmdb_ci_import
			load_redis_key
			fetch_import_status
			render :json => {:success => true, :content => render_to_string(:partial => "status_page")}
		else
			render :json => {:success => true, :content => render_to_string(:partial => "new_import")}
		end
	end

	def match_records_by
		@ci_type = Cmdb::CiType.find_from_cache({id: params[:ci_type_id]})
		render :json => {:success => true, :content => render_to_string(:partial => "match_by_field")}
	end

	def create
		ci_type = Cmdb::CiType.find_from_cache({id: params[:cmdb_config_item][:ci_type_id]})
		if session[:items_import].blank? && params[:file].blank?
			show_error( t(:'cmdb.import.flash.no_file') )
		elsif session[:items_import].blank? || !params[:file].blank?
			process_file(ci_type)
		elsif session[:items_import][:file_path].nil? || session[:items_import][:file_name].nil? || params[:fields].blank?
			session.delete(:items_import)
			show_error( t(:'cmdb.import.flash.failure') )
		elsif fields_mapped?(:items_import)
			enqueue_job(ci_type.id)
		end
	end

	def status_message
		import_status = get_others_hash_key(@redis_key,:import_in_progress)
		render :json => { :success => true, :status => ("true".eql? import_status) , :import_status => @current_status, :failed_details => @failed_details }.to_json
	end

	private

	def process_file(ci_type)
		@default_fields = Asset::ItemsImport::label_vs_column_names.keys
		reorder_default_fields if Account.current.multi_workspace_mode?
		@default_fields = @default_fields - ['usage_type'] unless ci_type.is_hardware?
		@ci_type_fields = ci_type.get_path_fields
		@parameters ||= parse(params, :cmdb_config_item)
		begin
			store_file(:items_import)
			read_file session[:items_import][:file_path], true, true, true
			session[:items_import][:csv_count] = @rows.size
			if @rows.size < 1
				show_error(t(:'cmdb.import.flash.empty_file'))
			elsif @rows[0].any? {|e| e.blank?} 
				show_error(t(:'cmdb.import.flash.file_header_error'))
			else
				render :json => {:success => true, :content => render_to_string(:partial => "map_fields")}
			end
		rescue => e
			e.message == FILE_SIZE_ERROR ? show_error(t(:'cmdb.import.flash.file_size_greater')) : show_error( t(:'cmdb.import.flash.wrong_format') )
		end
	end

	def reorder_default_fields
		@default_fields.delete('workspace')
		@default_fields.insert(1, 'workspace')
	end

	def enqueue_job(ci_type_id)
		items_params = { 	
			:ci_type_id => ci_type_id, :user_id => current_user.id,
			:file_name => @file_name, :file_path => @file_location, 
			:items =>{ :fields => params[:fields], :ci_type_fields => params[:level_field_attributes], 
				match_by_field: params[:cmdb_config_item][:match_by_field]},
			date_format: params[:date_format]
		}
		SidekiqWorker.enqueue(Asset::ConfigItemsImport , items_params)
		current_account.create_config_items_import({:status => 1})
		reset_redis_keys(@items_count-1,current_user.id)
		fetch_import_status
		render :json => {:success => true, :content => render_to_string(:partial => "status_page")}
	end

	def show_error(error_msg)
		session.delete(:items_import)
		render body: error_msg, status: :bad_request and return
	end

	def reset_redis_keys(cis_count, agent_id)
		set_others_hash_keys(@redis_key,[:total,cis_count,:added,0,:updated,0,:failed,0,:agent,agent_id,:import_in_progress,true])
		remove_others_redis_key(@failure_redis_key)
	end

	def get_redis_keys
		import_status = get_others_hash_keys(@redis_key)
		{
			:total => import_status["total"] || 0,
			:added => import_status["added"] || 0,
			:updated => import_status["updated"] || 0,
			:failed => import_status["failed"] || 0
		}
	end

	def load_redis_key
		@redis_key = Redis::RedisKeys.key(:cmdb_items_import, current_account.id)
		@failure_redis_key = Redis::RedisKeys.key(:cmdb_items_import_failure, current_account.id)
	end

	def fetch_import_status
		@current_status = get_redis_keys
		@failed_details = get_others_redis_list(@failure_redis_key)
		agent_id = get_others_hash_key(@redis_key,:agent)
		@import_agent = current_account.all_users.find(agent_id) if agent_id
	end

	def load_items_import
		@cmdb_ci_import = current_account.config_items_import
	end

	def set_selected_tab
    	@selected_tab = is_assets_enabled? ? :inventory : :cmdb
  	end

end
