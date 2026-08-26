# frozen_string_literal: true
module Offboarding
  module OffboardingListMethods
    private

    def num?(str)
      Integer(str.to_s)
    rescue ArgumentError
      false
    else
      true
    end

    def load_default_filter(filter_name)
      params[:filter_name] = filter_name
      @offboarding_filter = current_account.custom_offboarding_request_filters.new(Offboarding::Filters::CustomRequestFilter::MODEL_NAME)
      @offboarding_filter.query_hash = @offboarding_filter.default_filter(filter_name)
    end

    def load_offboarding_request_filter
      filter_name = offboarding_request_filter
      if !num?(filter_name)
        load_default_filter(filter_name)
        params[:data_hash] = @offboarding_filter.query_hash if params[:wf_order] && params[:wf_order_type]
      else
        @offboarding_filter = current_account.custom_offboarding_request_filters.find_by(id: filter_name)
        if @offboarding_filter.nil?
          load_default_filter(Offboarding::Filter::DEFAULT_FILTER)
          params[:data_hash] = @offboarding_filter.query_hash if params[:wf_order] && params[:wf_order_type]
          set_cookies
          return
        end
        @offboarding_filter.query_hash = @offboarding_filter.data[:data_hash]
        params.merge!(@offboarding_filter.attributes["data"].except(:wf_order, :wf_order_type))
      end
      set_cookies
    end

    def set_cookies
      cookies[:filter_name] = @offboarding_filter.id ? @offboarding_filter.id : @offboarding_filter.name
      cookies[:wf_order] = @offboarding_filter.order
      cookies[:wf_order_type] = @offboarding_filter.order_type
    end

    def offboarding_request_filter
      stored_key = params[:filter_key] || params[:filter_name]
      return (stored_key ? stored_key : (cookies[:filter_name].presence || 'my_open'))
    end

    def custom_search?
      (!params[:list_headers] || !!params[:type])
    end

    def ember_custom_search?
      params[:data_hash].present? || params[:advanced_data_hash].present?
    end
  end
end
