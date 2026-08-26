# frozen_string_literal: true
class Itil::OrchestrationServerController < ApiApplicationController
  include Itil::OrchestrationServerConstants
  include Va::OrchestrationConstants
  include Workflow::OsrCommonMethods
  include Redis::OthersRedis

  skip_before_action :load_object, :build_object
  after_action :persist_osr_data, only: [:create, :destroy]

  # rubocop:disable Metrics/AbcSize
  def index
    newrelic_begin_rescue do
      page_number = params[:page_number].to_i
      start_value = (!page_number.zero?) ? (page_number - 1) * OSR_PAGINATION_COUNT : 0
      response = consumer_request_call(OSR_INDEX_URL % {account_id: current_account.id, per_page: OSR_PAGINATION_COUNT, start: start_value}).get
      parse_response(response)
      render '/response', status: @response_data[:status_code] || 200
    end
  end
  # rubocop:enable Metrics/AbcSize

  def create
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_CREATE_URL % {account_id: current_account.id, account_name: current_account.domain}, params[cname]).post
      parse_response(response)
      render '/response', status: @response_data[:status_code]
    end
  end

  def show
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_URL % {account_id: current_account.id, id: params[:id]}).get
      parse_response(response)
      render '/response', status: @response_data[:status_code]
    end
  end

  def update
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_UPDATE_URL % {account_id: current_account.id}, params[cname]).put
      parse_response(response)
      render '/response', status: @response_data[:status_code]
    end
  end

  def destroy
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_URL % {account_id: current_account.id, id: params[:id]}).delete
      parse_response(response)
      render '/response', status: @response_data[:status_code]
    end
  end

  def regenerate_token
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_REGENERATE_URL % {account_id: current_account.id, id: params[:id]}).get
      parse_response(response)
      render '/response', status: @response_data[:status_code]
    end
  end

  # rubocop:disable Metrics/AbcSize
  def search
    newrelic_begin_rescue do
      response = consumer_request_call(OSR_SEARCH_URL % {account_id: current_account.id, search_string: "count=15&filter[name]=#{params[:q]}"}).get
      if response.body.present? && response.body['data'].present?
        @response_data = response.body['data'].map { |res| { id: res['name'], name: res['name'] } }
      else
        @response_data = []
      end
      render '/response', status: response.status
    end
  end

  def persist_osr_data
    return {} unless @response_data[:data].present?
    key = Itil::RedisKeys::WF_OSR % { account_id: current_account.id }
    osr_name = @response_data[:data]['name']
    if destroy? && is_others_redis_sismember?(key, osr_name)
      remove_other_smember(key, osr_name)
    elsif create? && !is_others_redis_sismember?(key, osr_name)
      get_others_redis_sadd(key, osr_name)
    end
  end

  def requires_feature(feature)
    render_request_error(:require_feature, 403, feature: feature) unless current_account.workflow_apps? || current_account.workflow_orchestration?
  end

  private

  def feature_name
    :workflow_orchestration
  end

  def validate_filter_params
    super([:page_number])
  end

  def validate_params
    params[cname].permit(*PERMITTED_VALUES)
  end

  def sanitize_params
    SANITIZED_ATTR.each do |osr_attr|
      params[cname][osr_attr] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(params[cname][osr_attr])) if params[cname][osr_attr].present?
    end
  end

  # rubocop:disable Metrics/AbcSize
  def parse_response(response)
    if response.body.dig('meta', 'exit-code').zero?
      @response_data = { data: response.body.dig('result', 'data'), status_code: response.status }
      if index?
        resp_data = response.body
        page_count = (resp_data['total_count'] / OSR_PAGINATION_COUNT)
        page_count = page_count + 1 unless (resp_data['total_count'] % OSR_PAGINATION_COUNT).zero?
        resp_data['page_count'] = page_count
        @response_data = resp_data
      end
    else
      resp_msg = response.body.dig('meta', 'message').titleize.gsub(/\s+/, '').underscore if response.body.dig('meta', 'message').present?
      @response_data = { message: resp_msg || 'something_wrong', status_code: 400 }
    end
  end
  # rubocop:enable Metrics/AbcSize
end
