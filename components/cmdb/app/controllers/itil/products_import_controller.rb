# frozen_string_literal: true

module Itil
  class ProductsImportController < ::ApplicationController
    include Itil::RedisKeys
    include Itil::OthersRedis
    include ImportUtil
    include Asset::CiTypeToAssetType

	before_action { |c| c.requires_feature :cmdb }
	before_action :load_redis_key, only: [ :create, :status_message ]
	before_action :fetch_import_status, only: [ :status_message ]
	before_action :load_products_import, only: [ :show_import ]

	def show_import
		if @itil_products_import
			load_redis_key
			fetch_import_status
			render json: {success: true, content: render_to_string(partial: "status_page")}
		else
			render json: {success: true, content: render_to_string(partial: "new_import")}
		end
	end

	def create
		if session[:products_import].blank? && params[:file].blank?
			show_error( t(:'cmdb.import.flash.no_file') )
		elsif session[:products_import].blank? || !params[:file].blank?
			process_file
		elsif session[:products_import][:file_path].nil? || session[:products_import][:file_name].nil? || params[:fields].blank?
			session.delete(:products_import)
			show_error( t(:'cmdb.import.flash.failure') )
		elsif fields_mapped?(:products_import)
			enqueue_job
		end
	end

	def status_message
		import_status = get_others_hash_key(@redis_key, :import_in_progress)
		render json: { success: true, status: ("true".eql? import_status) , import_status: @current_status, failed_details: @failed_details }.to_json
	end

	def download_csv
		sample_csv = CSVBridge.generate do |csv|
			headers = []
			Cmdb::CmdbConstants::PRODUCT_DEFAULT_FIELDS.values.each { |field, _| headers << field[:label] }
			csv << headers
		end
		send_data sample_csv, disposition: "attachment; filename=products_import.csv", content_type: 'application/octet-stream'
	end

	private

	def process_file
		@default_fields = Cmdb::ProductsImport::LABEL_VS_COLUMN_NAMES.keys
		@parameters ||= parse(params, :product)
		begin
			store_file(:products_import)
			read_file session[:products_import][:file_path], true, true, true
			session[:products_import][:csv_count] = @rows.size
			if @rows.size < 1
				show_error(t(:'cmdb.import.flash.empty_file'))
			elsif @rows[0].any? { |e| e.blank? }
				show_error(t(:'cmdb.import.flash.file_header_error'))
			elsif @rows.size < 2
				show_error(t(:'cmdb.import.flash.file_has_no_record'))
			else
				render json: {success: true, content: render_to_string(partial: "map_fields")}
			end
		rescue => e
			(e.message == FILE_SIZE_ERROR) ? show_error(t(:'cmdb.import.flash.file_size_greater')) : show_error( t(:'cmdb.import.flash.wrong_format') )
		end
	end

	def enqueue_job
		products_params = {
			user_id: current_user.id,
			file_name: @file_name, file_path: @file_location,
			products: { fields: params[:fields]}
		}
		SidekiqWorker.enqueue(Cmdb::ItilProductsImport , products_params)
		current_account.create_products_import({status: 1})
		reset_redis_keys(@items_count - 1, current_user.id)
		fetch_import_status
		render json: {success: true, content: render_to_string(partial: "status_page")}
	end

    def show_error(error_msg)
      session.delete(:products_import)
      render body: error_msg, status: :bad_request and return
    end

	def reset_redis_keys(products_count, agent_id)
		set_others_hash_keys(@redis_key, [:total, products_count, :added, 0, :updated, 0, :failed, 0, :agent, agent_id, :import_in_progress, true])
		remove_others_redis_key(@failure_redis_key)
	end

	def get_redis_keys
		import_status = get_others_hash_keys(@redis_key)
		{
			total: import_status["total"] || 0,
			added: import_status["added"] || 0,
			updated: import_status["updated"] || 0,
			failed: import_status["failed"] || 0
		}
	end

	def load_redis_key
		@redis_key = Redis::RedisKeys.key(:products_import, current_account.id)
		@failure_redis_key = Redis::RedisKeys.key(:products_import_failure, current_account.id)
	end

	def fetch_import_status
		@current_status = get_redis_keys
		@failed_details = get_others_redis_list(@failure_redis_key)
		agent_id = get_others_hash_key(@redis_key, :agent)
		@import_agent = current_account.all_users.find(agent_id) if agent_id
	end

    def load_products_import
      @itil_products_import = current_account.products_import
    end
  end
end
