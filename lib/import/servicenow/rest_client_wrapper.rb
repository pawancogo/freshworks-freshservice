class Import::Servicenow::RestClientWrapper
   
    class SnowAPIError < StandardError
    end

    attr_reader :user_name,:password,:domain_url 
    include Import::Constants

	def initialize(params)
		@user_name = params[:user_name]
		@password = params[:password]
		@domain_url = params[:domain_url]
	end

	def ticket_fields   
		url = "/table/incident?sysparm_limit=1"
		make_api_request url
    end
    
    def change_fields
        url = "/table/change_request?sysparm_limit=1"
		make_api_request url
    end

    def release_fields
        url = "/table/rm_release?sysparm_limit=1"
        make_api_request url
    end

    def problem_fields
        url = "/table/problem?sysparm_limit=1"
        make_api_request url
    end

	def groups_count 
        get_records_count "sys_user_group"
    end

    def groups offset,limit
    	get_records "sys_user_group",offset,limit
    end

    def users_with_roles_count
          get_records_count "sys_user_has_role"
    end

    def users_with_roles offset,limit      
        url = "/table/sys_user_has_role?sysparm_fields=user.sys_id,role.name"
        make_api_request url
    end

    def users_count
    	get_records_count "sys_user"
    end

    def users offset,limit
    	get_records "sys_user",offset,limit
    end

    def incidents_count
    	get_records_count "incident"
    end

    def changes_count
        get_records_count "change_request"
    end

    def release_count
        get_records_count "rm_release"
    end

    def problem_count
        get_records_count "problem"
    end

    def incidents offset,limit
    	get_records "incident",offset,limit
    end

    def change offset,limit
        get_records "change_request",offset,limit
    end

    def release offset,limit
        get_records "rm_release",offset,limit
    end

    def problem offset,limit
        get_records "problem",offset,limit
    end

    def notes_present? sys_id
    	url = "/table/sys_journal_field?element_id=#{sys_id}&sysparm_limit=1"
    	make_api_request url
    end

    def notes sys_id
    	url = "/table/sys_journal_field?element_id=#{sys_id}&&sysparm_query=ORDERBYsys_created_on"
    	make_api_request url
    end

    def attachments_present? model_sys_id
    	url = "/table/sys_attachment?table_sys_id=#{model_sys_id}&sysparm_limit=1"
    	make_api_request url
    end

    def attachments model_sys_id
    	url = "/table/sys_attachment?table_sys_id=#{model_sys_id}"
    	make_api_request url
    end

    def encoded_binary_data sys_attachment_id
    	url = "/table/sys_attachment_doc?sys_attachment=#{sys_attachment_id}&sysparm_query=ORDERBYposition"
    	make_api_request url
    end
   
    private

        def parse_response response  
           JSON.parse(response)["result"]
    	end

    	def make_api_request url
            endpoint = domain_url + SNOW_API_VERSION + url
            begin
                retry_times = 3
                headers =  { 
                        "Authorization" => "Basic #{Base64.strict_encode64("#{user_name}:#{password}")}",
                        "Content-Type" => 'application/json'
                        }
                
                response = RestClient::Request.execute(method: :get,url: endpoint,headers: headers,
                    :read_timeout => SNOW_IMPORT_READ_TIME_OUT,:open_timeout => SNOW_IMPORT_OPEN_TIME_OUT)
                
                parse_response response
            rescue Timeout::Error,Errno::ETIMEDOUT => e
                if retry_times > 0  
                   sleep(2)
                   retry_times -= 1
                   retry
                else
                    raise Timeout::Error
                end
            rescue => e
                if e.http_code == 404
                    raise RestClient::ResourceNotFound
                elsif e.http_code == 401
                    raise RestClient::Unauthorized                
                elsif e.http_code == 403
                    raise RestClient::Forbidden
                else
      	            raise SnowAPIError
                end
            end 
    	end


        def get_records_count table_name
        	url = "/stats/#{table_name}?sysparm_limit=1&sysparm_count=true"
        	make_api_request url
        end

        def get_records table_name,offset,limit
        	url = "/table/#{table_name}?sysparm_limit=#{limit}&sysparm_offset=#{offset}"
        	make_api_request url
        end
end


