module SearchService
  class Client
    attr_accessor :account_id

    def initialize(account_id,is_sandbox=false)
      @account_id = account_id
      @is_sandbox = is_sandbox
    end

    def query(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::Request.new(query_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end

    def list(payload = nil, uuid = nil, additional_log_info = {}, document_name = nil)
      SearchService::Request.new(list_path(document_name), :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end

    def multi_query(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::Request.new(multi_query_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end
   
    def multi_aggregate(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::Request.new(multi_aggregate_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end

    def multi_query_request(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::ParallelRequest.new(multi_query_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info)
    end

    def itam_query(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::Request.new(itam_query_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end

    def itam_multi_query(payload = nil, uuid = nil, additional_log_info = {})
      SearchService::Request.new(itam_multi_query_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info).response
    end

    def aggregate(payload = nil, uuid = nil, additional_log_info = {})
      query_request = SearchService::Request.new(aggregate_path, :post, uuid, payload, request_headers(uuid), @account_id, additional_log_info)
      log_archived_ticket_fetch_request(additional_log_info&.dig(:documents), query_request.response&.headers) # logger introduced for analyzing stats of archive_tickets document fetch, to be removed latter
      query_request.response
    end

    def write_object(entity, version, parent_id, type, url = nil, uuid = nil)
      id = entity['id']
      entity = entity.respond_to?(:to_esv2_json) ? entity.to_esv2_json : entity.except('id').to_json
      payload = { payload: entity, version: version }
      if url
        write_to_crawler(payload, type, id, uuid, url)
      else
        #parent_id should not be sent as paramter to crawler API
        payload[:parent_id] = parent_id
        write_request = SearchService::Request.new(write_path(type, id), :post, uuid, payload.to_json, request_headers(uuid), @account_id)
        write_request.response
      end
    end

    def write_count_object(entity, version, type, uuid = nil)
     id = entity['id']
     entity = entity.respond_to?(:to_search_count_es_json) ? entity.to_search_count_es_json : entity.except('id').to_json
     payload = { payload: entity, version: version }
     write_request = SearchService::Request.new(write_path(type, id) , :post, uuid, payload.to_json, request_headers(uuid), @account_id)
     write_request.response
    end

    # def update_by_query(payload, type)
    #   uuid = generate_uuid
    #   update_query_request = SearchService::Request.new(update_query_path(type), :put, uuid, payload, request_headers(uuid), @account_id)
    #   update_query_request.response
    # end

    def delete_object(type, id, del_frm_crawler = false, uuid = nil)
      SearchService::Request.new(crawler_path(type, id), :delete, uuid, {}.to_json, request_headers(uuid), @account_id) if del_frm_crawler
      delete_request = SearchService::Request.new(delete_path(type, id), :delete, uuid, {}.to_json, request_headers(uuid), @account_id)
      delete_request.response
    end

    def delete_object_v2(type, id, version, uuid = nil)
      payload = { version: version }
      delete_request = SearchService::Request.new(delete_with_version_path(type, id), :delete, uuid, payload.to_json, request_headers(uuid), @account_id)
      delete_request.response
    end

    def tenant_bootstrap
      uuid = generate_uuid
      tenant_request = SearchService::Request.new(tenants_path, :post, uuid, tenant_payload.to_json, request_headers(uuid), @account_id)
      tenant_request.response
    end

    def tenant_suspend
      uuid = generate_uuid
      tenant_request = SearchService::Request.new("#{tenant_path}/suspend", :put, uuid, {}.to_json, request_headers(uuid), @account_id)
      tenant_request.response
    end

    def tenant_destroy
      uuid = generate_uuid
      tenant_request = SearchService::Request.new(tenant_path, :delete, uuid, {}.to_json, request_headers(uuid), @account_id)
      tenant_request.response
    end

    def tenant_reactivate
      uuid = generate_uuid
      tenant_request = SearchService::Request.new("#{tenant_path}/reactivate", :put, uuid, {}.to_json, request_headers(uuid), @account_id)
      tenant_request.response
    end

    #V1 Methods
    # def tenant_rollback
    #   uuid = Thread.current[:message_uuid].try(:first) || UUIDTools::UUID.timestamp_create.hexdigest
    #   tenant_request = SearchService::Request.new(tenant_path, :delete, uuid, {}.to_json, request_headers(uuid), @account_id)
    #   tenant_request.response
    # end

    # def activate
    #   uuid = Thread.current[:message_uuid].try(:first) || UUIDTools::UUID.timestamp_create.hexdigest
    #   tenant_request = SearchService::Request.new(tenant_path, :put, uuid, {}.to_json, request_headers(uuid), @account_id)
    #   tenant_request.response
    # end

    def remove_docs_of(type, additional_log_info = {})
      uuid = generate_uuid
      delete_request = SearchService::Request.new(model_delete_path(type), :delete, uuid, {}.to_json, request_headers(uuid), @account_id, additional_log_info)
      delete_request.response
    end

    private

      def generate_uuid
        uuid = Thread.current[:message_uuid]
        if uuid.is_a?(Array) #TODO: remove this block when it is confirmed that uuid is not received as Array 
          Rails.logger.info "ES Writes UUID : #{uuid} received as array" 
          uuid = uuid.first
        end
        uuid || UUIDTools::UUID.timestamp_create.hexdigest
      end

      def request_headers(uuid)
        headers = { 
          'Content-type' => 'application/json',
          'Content-Encoding' => 'gzip, deflate',
          'X-Auth-Token' => ES_V2_CONFIG[:auth_token],
          'User-Agent' => '',
          'X-Request-Id' => uuid,
          'X-Amzn-Trace-Id' => "Root=#{uuid}"
        }
        headers['X-Meta-Sandbox-Account'] = true if @is_sandbox
        headers
      end

      # tenants URL for post requests
      def tenants_path
        SearchService::Constants::TENANTS_PATH
      end

      # tenant URL for put/delete requests
      def tenant_path
        SearchService::Constants::TENANT_PATH % { account_id: @account_id }
      end

      def query_path
        SearchService::Constants::QUERY_PATH % { account_id: @account_id }
      end

      def itam_query_path
        SearchService::Constants::ITAM_QUERY_PATH % { account_id: @account_id }
      end

      def itam_multi_query_path
        SearchService::Constants::ITAM_MULTI_QUERY_PATH % { account_id: @account_id }
      end

      def list_path(document_name)
        SearchService::Constants::LIST_PATH % { account_id: @account_id, document_name: document_name }
      end

      def write_path(document_name, id)
        SearchService::Constants::WRITE_PATH % { account_id: @account_id, document_name: document_name, id: id }
      end

      # def update_query_path(document_name)
      #   SearchService::Constants::UPDATE_QUERY_PATH % { account_id: @account_id, document_name: document_name }
      # end

      def delete_path(document_name, id)
        SearchService::Constants::DELETE_PATH % { account_id: @account_id, document_name: document_name, id: id }
      end

      def delete_with_version_path(document_name, id)
        SearchService::Constants::DELETE_WITH_VERSION_PATH % { account_id: @account_id, document_name: document_name, id: id }
      end

      def model_delete_path(document_name)
        SearchService::Constants::ALIAS_DELETE_PATH % { account_id: @account_id, document_name: document_name }
      end

      def multi_query_path
        SearchService::Constants::MULTI_QUERY_PATH % { account_id: @account_id }
      end

      def crawler_path(document_name, id)
        SearchService::Constants::CRAWLER_PATH % { account_id: @account_id, document_name: document_name, id: id }
      end

      def multi_aggregate_path
        SearchService::Constants::MULTI_AGGREGATE_PATH % { account_id: @account_id }
      end

      def aggregate_path
        SearchService::Constants::AGGREGATE_PATH % { account_id: @account_id }
      end

      def write_to_crawler(payload, type, id, uuid, url)
        #url is a external url parameter sent from article model to hit crawler APIs provided by search platform.
        payload[:url] = url
        write_request = SearchService::Request.new(crawler_path(type, id), :post, uuid, payload.to_json, request_headers(uuid), @account_id)
      end

      def tenant_payload
        payload = { id: @account_id }
        payload[:language] = Account.current.language if Account.current.language.in?(SearchService::Constants::SUPPORTED_LANGUAGES)
        payload
      end

      def fetch_archived_tickets?(documents)
        Account.current.ticket_archival? && documents&.include?('archiveticket')
      end

      def log_archived_ticket_fetch_request(documents, headers)
        begin
          request_id = headers&.transform_keys(&:downcase)&.dig("x-request-id")
          Rails.logger.info "Fetch count via archiveticket document - account_id: #{Account.current.id} - request_id: #{request_id}" if fetch_archived_tickets?(documents)
        rescue Exception => e
          NewRelic::Agent.notice_error(e)
          Rails.logger.debug "Exception while logging the archiveticket count => #{e.message}"
        end
      end
  end
end
