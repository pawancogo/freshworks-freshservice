module Onboarding::OnboardingListMethods
    
  private

    def is_num?(str)
      Integer(str.to_s)
    rescue ArgumentError
      false
    else
      true
    end
  
    def load_default_filter(filter_name)
      params[:filter_name] = filter_name
      @onboarding_filter = current_account.custom_onboarding_request_filters.new(Onboarding::Filters::CustomRequestFilter::MODEL_NAME)
      @onboarding_filter.query_hash = @onboarding_filter.default_filter(filter_name)
    end
  
    def load_onboarding_request_filter
      filter_name = onboarding_request_filter
      if !is_num?(filter_name)
        load_default_filter(filter_name)
        params[:data_hash] = @onboarding_filter.query_hash if params[:wf_order] && params[:wf_order_type]
      else
        @onboarding_filter = current_account.custom_onboarding_request_filters.find_by(id: filter_name)
        if @onboarding_filter.nil?
          load_default_filter(Onboarding::Filter::DEFAULT_FILTER)
          params[:data_hash] = @onboarding_filter.query_hash if params[:wf_order] && params[:wf_order_type]
          set_cookies
          return
        end
        @onboarding_filter.query_hash = @onboarding_filter.data[:data_hash]
        params.merge!(@onboarding_filter.attributes["data"].except(:wf_order, :wf_order_type))
      end
      set_cookies
    end
  
    def set_cookies
      cookies[:filter_name] = @onboarding_filter.id ? @onboarding_filter.id : @onboarding_filter.name
      cookies[:wf_order] = @onboarding_filter.order
      cookies[:wf_order_type] = @onboarding_filter.order_type
    end

    def onboarding_request_filter
      stored_key = params[:filter_key] || params[:filter_name]
      return (stored_key ? stored_key : ((!cookies[:filter_name].blank?) ? cookies[:filter_name] : 'my_open'))
    end

    def custom_search?
      (!params[:list_headers] || !!params[:type])
    end

    def ember_custom_search?
      params[:data_hash].present? || params[:advanced_data_hash].present?
    end
end
