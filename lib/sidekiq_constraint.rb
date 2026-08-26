# frozen_string_literal: true

class SidekiqConstraint
	SKIP_PATHS = %w( stylesheets javascripts images )
	def matches?(request)
		# workaround for CVE-2022-23837 to limit the days param in sidekiq ui stats
		return false if request.params[:days].to_i > 180
		return false unless request.cookie_jar[:admin_user_credentials].present? || request.cookie_jar[:freshops_session].present?
		SKIP_PATHS.each do |path|
			return true if request.path.include?(path)
		end
		admin_user = nil
		Sharding.run_on_replica do
			cookie_data = request.cookie_jar[:freshops_session]
			if cookie_data.present?
				admin_user = AdminUser.find_by(email: get_email_from_cookie(cookie_data))
			else
				admin_user = AdminUser.find_by(persistence_token: request.cookie_jar[:admin_user_credentials].split(':').first)
			end
		end
		if admin_user && admin_user.has_role?(:resque)
			# Restricting the sidekiq actions like delete queue, retry, kill, delete job, search dead jobs from sidekiq UI for non-root users.
			# Allowing the POST method only to root users as all sidekiq actions calls are from POST method
			return false if Rails.env.production? && request.method == 'POST' && !admin_user.root_user?
			request_params = request.path&.split("/")
			request_params = request.env['REQUEST_URI']&.split("/") if request_params.nil?
  			selected_sq = (request_params&.include?("sk") && SIDEKIQ_UI_CONFIG) ? (request_params & SIDEKIQ_UI_CONFIG.keys) : nil
  			local_config = {}
  			if selected_sq.present?
  				temp_config = SIDEKIQ_UI_CONFIG[selected_sq[0]].with_indifferent_access
  				local_config = {
  					url: "redis://#{temp_config[:host]}:#{temp_config[:port]}",
			        network_timeout: SIDEKIQ_CLIENT_CONFIG[:timeout],
			        namespace: temp_config[:namespace]
  				}
				local_config.merge!({password: temp_config[:password]}) unless temp_config[:password].nil?
  			else
  				local_config = $sq_redis_config
  			end
  			Sidekiq.configure_server do |config|
		        config.redis = local_config
		    end
		    Sidekiq.configure_client do |config|
		        config.redis = local_config
		    end
			true
		else
			false
		end
	end

	# this cookie is setted by freshops-admin

	def get_email_from_cookie(cookie_data)
		begin
			cookie_data = Fdadmin::Authenticator.decode_jwt_token(cookie_data)
			cookie_data["email"]
		rescue
			return nil
		end
	end
end
