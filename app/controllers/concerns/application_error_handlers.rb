# frozen_string_literal: true
module ApplicationErrorHandlers
	extend ActiveSupport::Concern

	included do
		rescue_from ActionController::RoutingError, with: :record_not_found
		rescue_from ActiveRecord::RecordNotFound, with: :record_not_found
		rescue_from DomainNotReady, with: :record_not_found
		rescue_from ShardNotFound, with: :record_not_found
		rescue_from BadRequestException, with: :bad_request
		rescue_from ActionController::UnknownFormat, with: :unsupported_format
		rescue_from Mysql2::Error::ConnectionError, with: :db_conn_error
		rescue_from ActiveRecord::StatementInvalid, with: :db_query_error
		rescue_from ActiveRecord::AdapterNotSpecified, with: :adapter_not_specified
	end

	private

	def render_404
			render file: Rails.root.join('public', '404.html'), formats: [:html], status: :not_found, layout: false
		end

		def unsupported_format
			render file: Rails.root.join('public', '406.html'), formats: [:html], status: :not_acceptable, layout: false
		end

	JSON_404 = {errors: {error: "Record Not Found"}}.to_json
	def record_not_found(exception = nil)
		respond_to do |format|
			format.html {
				unless @current_account
					render "/errors/invalid_domain", status: :not_found, layout: false
				else
					render_404
				end
			}
			format.json do
				render json: JSON_404, status: :not_found
			end
			format.nmobile do
				render json: JSON_404, status: :not_found
			end
			format.widget do
				render json: JSON_404, status: :not_found
			end
		end
	end

	JSON_400 = {errors: {error: "Bad Request"}}.to_json
	def bad_request(ex=nil)
		respond_to do |format|
			format.html {
				flash[:notice] = I18n.t("application_errors.bad_request")
				redirect_back(fallback_location: ex && ex.fallback_location)
			}
			format.json do
				render json: JSON_400, status: :bad_request
			end
			format.nmobile do
				render json: JSON_400, status: :bad_request
			end
			format.widget do
				render json: JSON_400, status: :bad_request
			end
		end
	end

	def adapter_not_specified
		env['SHARD'] = nil
		head :unprocessable_entity, status: 422
	end

	def handle_error(error)
		result = {:error => error.message}
		respond_to do | format|
			format.xml  { render :xml => result.to_xml(indent: 2, root: :errors) }
			format.json { render :json => {:errors =>result}.to_json } 
			format.widget { render :json => {:errors =>result}.to_json } 
		end
	end

	def db_conn_error(excep)
		raise excep if !(BaseRedis.key_exists?(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS) && excep.message.include?('Lost connection to MySQL server during query')) # re-raise to follow existing handling if any
		head :bad_gateway # Sending 502 for mysql read only error during upgrades to auto retry from edge
	end

	def db_query_error(excep)
		raise excep if !(BaseRedis.key_exists?(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS) && (excep.message.include?('The MySQL server is running with the --read-only option') || excep.message.include?("Lost connection to MySQL server during query")))
		head :bad_gateway # Sending 502 for mysql read only error during upgrades to auto retry from edge
	end
end