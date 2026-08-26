# frozen_string_literal: true
module Ticket
  class FreddyTicketsController < Ticket::ApplicationController
    include Ticket::FreddyTicketsHelper
    include DefaultLocaleConcern
    include Freddy::FreddyCopilotMetricsConcern

    COPILOT = ::Freddy::CopilotConstants

    around_replica_for(actions: %i[solution_articles generate_article_summary generate_ticket_summary generate_resolution_notes])
    before_action(only: [:solution_articles, :generate_article_summary]) { |c| c.feature_enabled?(:response_suggester) }
    before_action(only: [:generate_ticket_summary]) { |c| c.feature_enabled?(:ticket_summary) }
    before_action(only: [:generate_resolution_notes]) { |c| c.feature_enabled?(:ticket_resolution_notes) }
    before_action(only: [:resolved_similar_tickets_summary]) { |c| c.feature_enabled?(:similar_ticket_suggester) }
    before_action :validate_params, only: [:generate_article_summary, :resolved_similar_tickets_summary, :generate_ticket_summary, :generate_resolution_notes, :reply_suggestion]

    def solution_articles
      response = Ticket::ResponseSuggester.new(ticket: @ticket).suggested_articles_and_groups_for_ticket
      if response.success?
        @response_data = get_permissible_articles_and_groups(response.body)
        send_metrics if @response_data[:articles].present? || @response_data['articles'].present?
        render '/response'
      else
        log_and_render_errors(response)
      end
    end

    def generate_summary
      if cached_response.nil? || ((generate_ticket_summary? || generate_resolution_notes? || resolved_similar_tickets_summary?) && params[cname][:regenerate])
        response = get_response
        return log_and_render_errors(response) unless response.success?
        update_redis_key('')
        status, @response_data = [202, {success: true}]
      elsif cached_response.empty?
        status, @response_data = [202, {success: true}]
      elsif generate_article_summary? && cached_response.present?
        status, @response_data = [200, JSON.parse(cached_response)]
      elsif cached_response.present?
        status, @response_data = get_cached_response
      end
      render '/response', status: status
    end

    alias generate_article_summary generate_summary
    alias generate_ticket_summary generate_summary
    alias generate_resolution_notes generate_summary
    alias reply_suggestion generate_summary
    alias resolved_similar_tickets_summary generate_summary

    def generate_copilot_report
      begin
        push_report_to_central
        render_data({ success: true } , status: :ok)
      rescue => e
        Rails.logger.error(e)
        render_service_errors
      end

    end

    protected

    def feature_enabled?(feature_name)
      render_request_error(:require_feature, 403, feature: feature_name) and return unless current_account.safe_send("#{feature_name}_enabled?") && current_account.freddy_copilot_addon?
    end

    private

    def validate_params
      permitted_fields = Ticket::FreddyTicketConstants::PERMITTED_FIELDS[feature_type]
      params[cname].permit(*permitted_fields)
      filter_obj = Ticket::FreddyTicketsValidation.new(params[cname])
      render_errors(filter_obj.errors, filter_obj.error_options) unless filter_obj.valid?(action)
    end

    def load_object
      log_and_render_404 unless ticket_obj
    end

    def ticket_obj
      @ticket ||= tickets_scoper.find_by(display_id: params[:id])
    end

    def allowed_to_access?
      check_freddy_privileges?(Ticket::FreddyTicketConstants::FREDDY_ENDPOINT_PRIVILEGES[action])
    end

    # using load object here will cause multi render error
    def validatable_workspace_id
      ticket_obj&.workspace_id
    end

    def tickets_scoper
      current_account.tickets.permissible(current_user)
    end

    def get_permissible_articles_and_groups(ml_response)
      Solution::Freddy::ArticlesHandler.new(ml_response: ml_response, current_user: current_user, workspace_id: ticket_obj.workspace_id, requester: Account.current.users.find_by(id: ticket_obj.requester_id)).permissible_articles_and_groups
    end

    def get_response
      if generate_article_summary? || reply_suggestion?
        log_copilot_metrics(event_type: 'reply_option_usage', context_type: 'response_suggester', ticket_ids: ticket_obj.display_id) if reply_suggestion?
        Ticket::ResponseSuggester.new(ticket: ticket_obj, options: intent_options).response_suggestions_for_ticket(params[cname])
      elsif resolved_similar_tickets_summary? && params[cname][:resolved_ticket_ids].present?
        Ticket::ResolvedSimilarTicketsSummary.new(ticket: ticket_obj, options: fetch_options.merge(params[cname])).call
      else
        SidekiqWorker.enqueue(Ticket::TicketSummaryWorker, ticket_summary_worker_args)
        OpenStruct.new(success?: true)
      end
    end

    def ticket_summary_worker_args
      {
        account_id: Account.current.id,
        ticket_id: ticket_obj.id,
        current_user_id: current_user.id,
        feature_name: feature_type,
        summary_type: fetch_options[:summary_type],
        target_lang: I18n.locale.to_s,
        regenerate: !!params.dig(cname, :regenerate),
        native_mobile: is_native_mobile?
      }
    end

    def send_copilot_analytics(context_type:, action:)
      Freddy::CopilotReportsGenerate.new(params: {
        action: action,
        context_type: context_type,
        ticket_id: ticket_obj.display_id,
        user_id: current_user.id
      }).call
    end

    def send_metrics
      event_type = COPILOT::TRS_ACTIONS[:REPLY_SUGGESTION_AVAILABLE]
      context_type = COPILOT::CONTEXT_TYPES[:RESPONSE_SUGGESTER]
      log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: ticket_obj.display_id)
      send_copilot_analytics(context_type: context_type, action: event_type)
    end
  end
end
