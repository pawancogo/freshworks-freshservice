module ServiceHelpers
	module ServiceHandler

		PM_SERVICE_URL = ServiceDetails::MICRO_SERVICE[:project_url]
			
		%W(index create edit show update destroy).each do |action|
			define_method("#{action}") do
				render :json => forward_request
			end
		end

		def forward_request
			begin
				port = Rails.env.development? ? "#{request.port}" : ''
				url = request.url.gsub(/.*(#{Portal.current ? Portal.current.portal_url.downcase : current_account.full_domain.downcase})(:(#{port})+)?/, PM_SERVICE_URL)
				method = (params["_method"] || request.method).downcase.to_sym
				raise ActionController::RoutingError if [:get, :post, :put, :delete].exclude? method
				header = ServiceHelpers::ServiceHandler.set_header(current_account, current_user, env['SHARD'].shard_name)
				url = url.split("?")[0] if Rails.env.test?
				local_params = ParamsHelper.mark_unsafe(params: params.dup)
				client = ServiceHelpers::ServiceClient.new(header, local_params, method, url, :pm_service)
				@ms_response = client.make_request
				@ms_response
			rescue Circuitbox::ServiceFailureError => sf_error
				ServiceHelpers::ServiceHandler.notify_error(sf_error, current_account, current_user, env['SHARD'].shard_name)
			rescue Circuitbox::OpenCircuitError => oc_error
				ServiceHelpers::ServiceHandler.notify_error(oc_error, current_account, current_user, env['SHARD'].shard_name)
      rescue StandardError => e
        options = {:skip_sns => true}
        options.merge!({:api_request=>true}) if api_request?
        ServiceHelpers::ServiceHandler.notify_error(e, current_account, current_user, env['SHARD'].shard_name, options)
        if api_request?
          @error_hash = {}
          @error_hash[:message] = JSON.parse(e.try(:http_body))
          @error_hash[:http_code] = e.try(:http_code)
        end
      end
		end

    def handle_ms_response(success_code = 200, failure_code = 400, options = {})
      if @ms_response && @ms_response.code == success_code
        @response_data = JSON.parse(@ms_response)
        add_link_header if options[:paginate] && @ms_response.headers[:nextpage].present?
        render '/response', status: success_code
      else
        if @error_hash.present?
          @response_data = @error_hash[:message] || ''
          http_code = @error_hash[:http_code] || failure_code
          render '/response', status: http_code
        else
          log_and_render_404
        end
      end
    end

    def add_link_header
      query_string  = '?'.freeze
      next_page = params[:page] ? params[:page].to_i+1 : 2
      request.query_parameters.merge!(page:next_page).each { |x, y| query_string += "#{x}=#{y}&" }
      url = url_for(only_path: false) + query_string.chop # concatenate url & chopped query string
      response.headers['Link'] = "<#{url}>; rel=\"next\""
    end

		def self.make_adhoc_call relative_path, method, options={}, data={}
			begin
				url = "#{PM_SERVICE_URL}#{relative_path}"
				header = ServiceHelpers::ServiceHandler.set_header(options[:account], options[:user], options[:shard])
				client = ServiceHelpers::ServiceClient.new(header, data, method.downcase.to_sym, url, :pm_service)
				soa_response = JSON.parse client.make_request
				soa_response.key?('current_page') ? soa_response : soa_response["object"] if soa_response
			rescue Circuitbox::ServiceFailureError => sf_error
				notify_error(sf_error, options[:account], options[:user], options[:shard])
			rescue Circuitbox::OpenCircuitError => oc_error
				notify_error(oc_error, options[:account], options[:user], options[:shard])
			rescue StandardError => e
				notify_error(e, options[:account], options[:user], options[:shard], {:skip_sns => true})
			end
		end

		private

    def api_request?
      request.path.starts_with?("/api".freeze)
    end

		def self.set_header account, user, shard
			{ :content_type => :json, :accept => :json, :account_id => account.id, :user_id => user['id'], 
		  		:locale => user['language'], :timezone => user['time_zone'], :account_shard_id => shard,
		   		:account_date_format => AccountConstants::DATEFORMATS[account.account_additional_settings_from_cache.date_format] ,
				:portal_id => Portal.current&.id
		    }
		end

		def self.notify_error e, account, user, shard, options = {}
			#BELOW DEBUGGER CAN BE REMOVED
			Rails.logger.debug "PM Error: Params: account_id: #{account.try(:id)}\t domain: #{account.try(:full_domain)}\tuser_id: #{user.id}\tException message: #{e.message}"
			if Rails.env.staging? || Rails.env.production?
				NewRelic::Agent.notice_error(e, {:custom_params => {:message => "Project Mgmt: Service Failure - #{e.message}", 
						:description => "Project Mgmt: Service Failure - #{e.message}", :error_class => "Error Class: #{e.class.name}"}} )

				ServiceHelpers::Notifier.sns(account.try(:id), account.try(:full_domain)) if !options.key?(:skip_sns)
      end
			raise ActiveRecord::RecordNotFound unless options[:api_request]
		end

	end

	module Notifier
		def self.sns(account_id, domain)
	        err_subject = "Project Service Down/Failure"
	        
	        notification_topic = SNS["pm_service_notification_topic"]
	        DevNotification.publish(notification_topic, err_subject, { :account_id => account_id, :domain => domain, :environment => Rails.env }.to_json) 
      end
	end
end