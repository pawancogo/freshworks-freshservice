# frozen_string_literal: true
class Solution::CuesController < Solution::ApplicationController
  skip_before_action :load_object
  before_action :check_kbase_insights_feature, :api_set_locale
  before_action :validate_params, only: [:feedback, :assign]
  before_action :sanitize_params, :build_ticket_object, :delegator_validation, only: :assign
  around_action :handle_freddy_errors

  include Helpdesk::Utils::LocaleMethods
  include Solution::KnowledgeCue::ResponseHelper
  include Solution::KnowledgeCue::Constants

  def suggested
    current_account.clear_knowledge_cue_refresh! if current_account.knowledge_cue_refresh?
    @response_data = Solution::KnowledgeCue::CuesList.new(params: params).call
    render '/response', status: 200
  end

  def assigned
    @response_data = Solution::KnowledgeCue::CuesList.new(params: params).call
    render '/response', status: 200
  end

  def show
    @response_data = Solution::KnowledgeCue::Details.new(params: params).call
    render '/response', status: 200
  end

  def feedback
    @response_data = Solution::KnowledgeCue::Feedback.new(params: params.merge(params[cname])).call
    render '/response', status: 200
  end

  def assign
    if @item.save_ticket
      save_cue_snapshot_details
      track_cue_assigned
      render '/response', status: 200
    else
      render_errors(@item.errors)
    end
  end

  def search_articles
    articles = Solution::Article.search({ search_term: params[:search_term], page: (params[:page] || 1),
                                          size: ARITCLES_RESULT_SIZE, context: ARTICLES_SEARCH_CONTEXT, knowledge_cue_articles: true }, current_portal)
    @response_data = { search_results: articles.as_json(article_options) }
    render '/response', status: 200
  end

  private
  def check_kbase_insights_feature
    feature_enabled = Account.current.kbase_insights_temp_flag_enabled? ? Account.current.kbase_insights_enabled? : Account.current.kbase_insights_onboard_enabled?
    render_request_error(:require_feature, 403, feature: 'Kbase Insights') unless feature_enabled
  end

  def validate_url_params
    params.permit(SHOW_QUERY_PARAMS, ApiConstants::DEFAULT_PARAMS)
  end

  def validate_params
    cue_ticket_validator = Solution::KnowledgeCueTicketValidation.new(params[cname], nil, false)
    render_custom_errors(cue_ticket_validator, true) unless cue_ticket_validator.valid?(action)
  end

  def sanitize_params
    tkt_hash = { ticket_body_attributes: { description_html: params[cname].delete(:description_html) }, email: current_user.email, requester_id: current_user.id }
    tkt_hash[:subject] = CUE_SUBJECT % { summary_text: params[cname].delete(:summary_text) }
    tkt_hash[:source] = TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]
    params[cname].merge!(permit_hash(tkt_hash))
  end

  def tickets_scoper
    current_account.tickets
  end

  def build_ticket_object
    @item = tickets_scoper.build(params[cname])
  end

  def delegator_validation
    cue_ticket_delegator = Solution::KnowledgeCueTicketDelegator.new(@item)
    render_custom_errors(cue_ticket_delegator, true) unless cue_ticket_delegator.valid?(action)
  end

  def save_cue_snapshot_details
    @response_data = Solution::KnowledgeCue::CueAssign.new(params: params.merge({ticket: @item})).call
    @response_data = @response_data.with_indifferent_access if @response_data.is_a?(Hash)
    save_cue_snapshot_id
    process_and_save_description
    # @item.push_to_central_v2 - can be uncommented when reports support is needed
  end

  def save_cue_snapshot_id
    @item.schema_less_ticket.update_columns(text_tc04: @item.schema_less_ticket.text_tc04.deep_merge(knowledge_cue_info: { snapshot_id: @response_data[:cue_snapshot_id] }))
  end

  def process_and_save_description
    description = @item.description.gsub(CUE_ID_PLACEHOLDER, @response_data[:cue_snapshot_id].to_s)
    description_html = @item.description_html.gsub(CUE_ID_PLACEHOLDER, @response_data[:cue_snapshot_id].to_s)
    @item.ticket_body.update_columns(description: description, description_html: description_html)
  end

  def check_privilege
    return false unless super
    render_request_error(:access_denied, 403) if action.eql?(:search_articles) && !current_user.privilege?(:publish_solution)
  end

  def article_options
    { root: false, only: [:id, :title, :status], methods: [:keywords, :approval_requested], tailored_json: true }
  end

  def allowed_permit_action?
    action_name.in?(%w(feedback assign))
  end

  def accessible_permit_keys
    Solution::KnowledgeCue::Constants.const_get("CUE_#{action.upcase}_FIELDS")
  end

  def track_cue_assigned
    Freddy::Instrumentation::KbInsightsHandler.new(params: { event_type: :cue_assigned, cue_id: params[:id] }).call
  end
end
