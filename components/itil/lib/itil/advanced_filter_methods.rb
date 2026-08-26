# frozen_string_literal: true
module Itil
  module AdvancedFilterMethods
    include ::Search::ListErrorMethods
    include ::Itil::EmberControllerMethods

    VALID_ES_CONTROLLERS = %w(Change::ChangesController Release::ReleasesController)
    DEFAULT_PRELOAD_ASSOCIATIONS = [:itil_module_status, :custom_field, :additional_data]
    CHANGE_PRELOAD_ASSOCIATIONS = DEFAULT_PRELOAD_ASSOCIATIONS + [:change_body, :multi_select_values]
    RELEASE_PRELOAD_ASSOCIATIONS = DEFAULT_PRELOAD_ASSOCIATIONS + [:release_body]

    private

    def default_filters_v2?
      filters_v2? && params[:wf_order] && params[:wf_order_type]
    end

    def search_service_error?
      @error_msg && filters_v2?
    end

    def fetch_matching_tickets(objects_list, filter)
      return super if !fetch_from_es? || fallback_db?
      handle_es_search_errors(objects_list, filter) do
        @es_filter_obj = Itil::ItilEsFilter.new(params, request.request_id)
        @es_filter_obj.filter(params[:advanced_data_hash].present?)
      end
    end

    def fetch_from_es?
      return @fetch_from_es if defined?(@fetch_from_es)
      @fetch_from_es = filters_v2? && VALID_ES_CONTROLLERS.include?(self.class.to_s)
    end

    def handle_es_search_errors(objects_list, filter, &block)
      begin
        yield
      rescue ::SearchService::Errors::RequestTimedOutException, ::SearchClient::Errors::RequestTimedOutException,
        ::SearchService::Errors::ServiceUnavailableException, ::SearchService::Errors::ServerNotUpException,
        ::SearchService::Errors::GatewayTimeoutException, ::Circuitbox::ServiceFailureError => e
        @timeout_error_msg = "SearchService Read request timed out #{e.message}"
        handle_search_error(e, objects_list, filter)
      rescue => e
        @timeout_error_msg = "SearchService Error - #{e.message}"
        handle_search_error(e, objects_list, filter)
      end
    end

    def handle_search_error(exception, objects_list, filter)
      log_search_error(exception)

      # Fallback to 'my_open' filter with default params
      fallback_params = (params['filter_name'].eql?('my_open') && !ember_custom_search?) ? params : build_fallback_filter_params
      matched_records = objects_list.filter_records(params: fallback_params, filter: filter)
      matched_records
    end

    def log_search_error(exception)
      ::Rails.logger.info("#{@timeout_error_msg} for account id #{::Account.current.id} and user_id #{::User.current.id} in ES Itil #{cname} Filter Search")
      ::NewRelic::Agent.notice_error(exception, { account_id: ::Account.current.id, message: "Error in Itil #{cname} ES Filter Search - #{@timeout_error_msg}" })
    end

    def build_fallback_filter_params
      params['page'] = 1
      # Build params for 'my_open' filter as a safe fallback
      fallback_params = params.to_unsafe_h.deep_dup

      fallback_params['filter_name'] = 'my_open'
      fallback_params['data_hash'] = get_fallback_filter_class.default_field_filters[:my_open]

      ::ActionController::Parameters.new(fallback_params)
    end

    def get_fallback_filter_class
      cname.eql?('change') ? ::Itil::Filters::CustomChangeFilter : ::Itil::Filters::CustomReleaseFilter
    end

    def render_private_api_index
      fetch_private_index_data
      preload_lookup_data
      render_index_options_view(build_meta)
    end

    def build_meta
      meta = super
      if @timeout_error_msg
        meta[:search_error] = true
      elsif advanced_filter_enabled? && @es_filter_obj
        meta[:count] = @es_filter_obj.count
      end
      meta
    end

    def fallback_db?
      return @fallback_db if defined?(@fallback_db)
      @fallback_db = params['fallback']&.eql?('db')
    end

    def advanced_filter_enabled?
      %w(change release).include?(cname)
    end

    def get_search_preload_association
      preload_associations = default_preload_associations
      params[:include].each do |include_attr|
        case include_attr
        when 'agent'
          preload_associations << :responder_fetch_selected_only
        when 'requester'
          preload_associations << [:requester_only_fetch_name, { requester_only_fetch_name: :avatar }, { requester_only_fetch_name: :location }]
        else
          preload_associations << include_attr.to_sym
        end
      end
      preload_associations
    end

    def default_preload_associations
      case cname
        when 'change'
          CHANGE_PRELOAD_ASSOCIATIONS
        when 'release'
          RELEASE_PRELOAD_ASSOCIATIONS
      end
    end
  end
end
