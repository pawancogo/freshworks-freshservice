module Ticket::TicketListMethods
  include Redis::RedisKeys

  private

    def archived_view?
      false # can be overridden if needed
    end

    def is_num?(str)
      Integer(str.to_s)
     rescue ArgumentError
      false
     else
      true
    end

    def redis_key
      session_id = session[:session_id]
      HELPDESK_TICKET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
    end

    def cache_filter_params
      @cached_filter_data = params.except(:action, :controller, :list_headers, :type, :ticket, :authenticity_token, :format, :only, :include, :version)
      @cached_filter_data.delete(:cache) if ember_custom_cache? && (!params['data_hash'].present? || params[:wf_type].present?)
      @cached_filter_data['data_hash'] = @cached_filter_data['data_hash'].to_json if @cached_filter_data['data_hash'].is_a?(Array)
      begin
        set_tickets_redis_key(redis_key, @cached_filter_data.to_json, 86400)
      rescue Exception => e
        NewRelic::Agent.notice_error(e) 
      end
      @cached_filter_data
    end

    # Handled for both legacy and ember list view for caching query params
    # details in redis for adjacent list computation in ticket details page
    def cache_filter_params?
      ((current_action?('filtered_index') && custom_search?) || (private_index_action? && ember_custom_cache?)) && !wlm_filter?
    end

    def set_adjacent_list?
      primary_check = (current_action?('filtered_index') || (private_index_action? && !count_only?)) && !wlm_filter?
      primary_check && @error_msg.blank?
    end

    def clear_cached_ticket_filters
      remove_tickets_redis_key(redis_key)
    end

    def wlm_filter?
      params[:filter_name].eql?('wlm') # Will be true when called from wlm manage assignments, filter need not to be cached
    end

    def add_requester_filter
      email = params[:email]
      requester_id = params[:requester_id]
      unless email.blank? && requester_id.blank?
        requester = requester_id.blank? ? current_account.user_emails.user_for_email(email) :
                            current_account.all_users.contacts.find_by(id: requester_id)
        @user_name = email
        unless requester.nil?
          params[:requester_id] = requester.id;
        else
          render json: { errors: { no_email: true }}.to_json and return
        end
      end
      department_name = params[:department_name]
      department_id = params[:department_id]
      unless department_name.blank? && department_id.blank?
        department = department_id.blank? ? current_account.departments.find_by(name: department_name) :
                            current_account.departments.find_by(id: department_id)
        unless(department.nil?)
          params[:department_id] = department.id
        else
          render json: { errors: { no_department: true }}.to_json
        end
      end
    end

    def check_autorefresh_feature
      @is_auto_refresh_feature = current_account.features_included?(:auto_refresh)
    end

    def get_cached_filters
      return params[:cached_filters] if params[:list_headers]
      tries = 3
      count = 0
      begin
        session_id = session[:session_id]
        filters_str = get_tickets_redis_key("HELPDESK_TICKET_FILTERS:#{current_account.id}:#{current_user.id}:#{session_id}")
        JSON.parse(filters_str).symbolize_keys! if filters_str
      rescue => e
        NewRelic::Agent.notice_error(e, {:key => redis_key, 
          :value => filters_str,
          :class => filters_str.class.name,
          :uri => request.url,
          :referer => request.referer,
          :count => count,
          :description => "Redis issue"})
        if count<tries
          count += 1
          retry
        else
          return
        end
      end
    end

    def report_ticket_filter
      begin
        session_id = session[:session_id]
        key_args = { account_id: current_account.id, user_id: current_user.id, session_id: session_id, report_type: params[:report_type] }
        reports_filters_str = get_tickets_redis_key(REPORT_TICKET_FILTERS % key_args)
        JSON.parse(reports_filters_str).symbolize_keys! if reports_filters_str
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end

    def load_cached_ticket_filters
      if custom_filter?
        @cached_filter_data = report_filter? ? report_ticket_filter : get_cached_filters
        if @cached_filter_data
          handle_unsaved_view
          @ticket_filter = current_account.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME)
          @ticket_filter = @ticket_filter.deserialize_from_params(@cached_filter_data)
          @ticket_filter.query_hash = JSON.parse(@cached_filter_data[:data_hash]) unless @cached_filter_data[:data_hash].blank?
          params.merge!(@cached_filter_data)
        end
      else 
        remove_tickets_redis_key(redis_key)
      end
    end

    def is_custom_filter_ticket?
      params[:requester_id].blank? and params[:tag_id].blank? and params[:company_id].blank?
    end

    def custom_filter?
      params[:filter].blank? and is_custom_filter_ticket?
    end

    def report_filter?
      !params[:report_type].blank?
    end
    
    def handle_unsaved_view
      unless @cached_filter_data[:unsaved_view].blank?
        params[:unsaved_view] = true
        @cached_filter_data.delete(:unsaved_view)
        return
      end
      # TODO: cache check can be removed once ember details page went live
      # with adjacent feature functionality changes moved to frontend
      return unless @cached_filter_data[:cache].eql?('true')
      params[:unsaved_view] = true
      @cached_filter_data.delete(:cache)
    end

    def load_default_filter(filter_name)
      params[:filter_name] = filter_name
      @ticket_filter = current_account.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME)
      @ticket_filter.query_hash = @ticket_filter.default_filter(filter_name)
      accessible = current_account.user_accesses.filter_accesses.new
      accessible.visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      @ticket_filter.accessibles << accessible
    end

    def load_ticket_filter
      return if @cached_filter_data
      filter_name = ticket_filter
      if !is_num?(filter_name)
        set_default_filter_data_hash(filter_name)
      else
        @ticket_filter = current_account.ticket_filters.find_by(id: filter_name)
        if @ticket_filter.nil? or !@ticket_filter.has_permission?(current_user)
          set_default_filter_data_hash(::Ticket::TicketsFilter::DEFAULT_FILTER)
          set_cookies
          return
        end
        @ticket_filter.query_hash = @ticket_filter.data[:data_hash]
        if params[:wf_order] && params[:wf_order_type]
          params.merge!(@ticket_filter.attributes["data"].except(:wf_order, :wf_order_type))
        else
          params.merge!(@ticket_filter.attributes["data"])
        end
      end
      # persisting cookies temporarily to facilitate seamless transition between legacy and ember ticket list view.
      # Cookies should not be persisted for ember view as we have moved all filter persistance logic to UI.
      set_cookies
    end

    def set_default_filter_data_hash(filter_name)
      load_default_filter(filter_name)
      params[:data_hash] = @ticket_filter.query_hash if params[:wf_order] && params[:wf_order_type]
    end

    def set_cookies
      cookies[:filter_name] = @ticket_filter.id ? @ticket_filter.id : @ticket_filter.name
      cookies[:wf_order] = @ticket_filter.order
      cookies[:wf_order_type] = @ticket_filter.order_type
    end

    def set_default_filter
      params[:filter] = 'all_tickets'.freeze if params[:filter].blank? && params[:query_hash].blank?
    end

    def load_user_view_perference
      @user_ticket_ui_preference ||= begin
        current_user.ticket_ui_preference&.to_sym || TicketConstants::DEFAULT_VIEW_PREFERENCE
      end
    end

    def card_view?
      @card_view ||= (is_native_mobile? || api_call? || load_user_view_perference.eql?(TicketConstants::CARD_VIEW))
    end

    def custom_search?
      (!params[:list_headers] || !!params[:type])
    end

    def ember_custom_search?
      return @ember_custom_search if defined?(@ember_custom_search)

      @ember_custom_search = params[:data_hash].present? || params[:advanced_data_hash].present?
    end

    def ember_custom_cache?
      params[:cache].eql?('true')
    end

    def fetch_from_es?
      @fetch_from_es ||= begin
        data_hash = params[:data_hash] || params.dig(:cached_filters, :data_hash)
        (self.class.eql?(Ticket::TicketsController) && !board_view_action?) || (data_hash && data_hash.to_s.include?(Filter::TicketEsFilter::TAGS_FILTER))
      end
    end

    def board_view_action?
        params[:action].eql?('board_view')
    end

    def count_from_db?
      params[:only].eql?('count') && Account.current.ticket_count_from_db?
    end

    def fetch_matching_tickets(tickets_list, filter = 'Helpdesk::Filters::CustomTicketFilter')
      return default_search_filter(tickets_list, filter) if count_from_db? || !fetch_from_es? || archived_view? || params['fallback']&.eql?('db') # flag will be removed after search capability
      handle_es_search_errors(tickets_list, filter) do
        @es_filter_obj = Filter::TicketEsFilter.new(params, request.request_id)
        @es_filter_obj.filter(params[:advanced_data_hash].present?)
      end
    end

    def handle_es_search_errors(tickets_list, filter, &block)
      begin
        yield
      rescue ::SearchService::Errors::RequestTimedOutException, ::SearchClient::Errors::RequestTimedOutException,
             ::SearchService::Errors::ServiceUnavailableException, ::SearchService::Errors::ServerNotUpException,
             ::SearchService::Errors::GatewayTimeoutException, ::Circuitbox::ServiceFailureError => e
        @timeout_error_msg = "SearchService Read request timed out #{e.message}"
        handle_search_error(e, tickets_list, filter)
      rescue ::Circuitbox::ServiceFailureError => e
        @timeout_error_msg = "Circuitbox::ServiceFailureError #{e.message}"
        handle_search_error(e, tickets_list, filter)
      rescue ::SearchService::Errors::InvalidValueException,
             ::SearchClient::Errors::InvalidValueException => e
        @timeout_error_msg = "SearchService Invalid value error - #{e.message}"
        handle_search_error(e, tickets_list, filter)
      rescue => e
        @timeout_error_msg = "SearchService Error - #{e.message}"
        handle_search_error(e, tickets_list, filter)
      end
    end

    def handle_search_error(exception, tickets_list, filter)
      log_search_error(exception)

      # Fallback to 'new_and_my_open' filter with default params
      fallback_params = (params['filter_name'].eql?('new_and_my_open') && !ember_custom_search?) ? params : build_fallback_filter_params
      matched_tickets = tickets_list.filter_records(params: fallback_params, filter: filter)
      matched_tickets
    end

    def log_search_error(exception)
      ::Rails.logger.info("#{@timeout_error_msg} for account id #{::Account.current.id} and user_id #{::User.current.id} in ES Ticket Filter Search")
      ::NewRelic::Agent.notice_error(exception, { account_id: ::Account.current.id, message: "Error in Ticket ES Filter Search - #{@timeout_error_msg}" })
    end

    def build_fallback_filter_params
      params['page'] = 1
      # Build params for 'new_and_my_open' filter as a safe fallback
      fallback_params = params.to_unsafe_h.deep_dup

      fallback_params['filter_name'] = 'new_and_my_open'
      fallback_params['data_hash'] = ::Helpdesk::Filters::CustomTicketFilter.get_query_hash('new_and_my_open')

      ::ActionController::Parameters.new(fallback_params)
    end

    def default_search_filter(tickets_list, filter)
      tickets_list.filter_records(params: params, filter: filter)
    end

    def card_view_preload_models
      [:requester, :ticket_states, :ticket_status, :group, :responder]
    end

    def response_from_es_filter?
      defined?(@es_filter_obj) && @items.is_a?(Array)
    end

    def eob_association_data(tickets)
      return if tickets.blank?
      association_data = []
      tickets.each do |ticket|
        next if ticket.blank?
        association_data << {
                              created_at: ticket.created_at,
                              deleted: ticket.deleted,
                              due_by: ticket.due_by,
                              human_display_id: ticket.human_display_id,
                              id: ticket.display_id,
                              subject: ticket.subject,
                              priority: {
                                id: ticket.priority,
                                name: ticket.priority_name
                              },
                              requester: {
                                id: ticket.requester_id,
                                name: ticket.requester_name,
                                email: ticket.requester.email,
                              },
                              responder: {
                                id: ticket.responder_id,
                                name: ticket.responder_name
                              },
                              status: {
                                id: ticket.status,
                                name: ticket.status_name
                              },
                              state: ticket.ticket_subject_style,
                              spam: ticket.spam,
                              archived: ticket.archive_ticket?,
                              workspace_id: ticket.workspace_id
                            }
      end
      association_data
    end
end
