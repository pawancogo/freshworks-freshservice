# frozen_string_literal: true
module PredictiveIntelligence
  module Constants
    SUGGESTION_TYPES = [
        ['SI', :similar_incidents, 'similar_incidents', 3, 'similar incidents']
    ]
    FEEDBACK_TYPES = [
        [:all_negative, 'ALL_NEGATIVE'],
        [:individual_positive, 'INDIVIDUAL_POSITIVE'],
        [:non_suggested_individual_positive, 'NON_SUGGESTED_INDIVIDUAL_POSITIVE']
    ]
    FEEDBACK_TYPES_SIMILAR_INCIDENTS = [
        [:similar_incident_tab_clicked, 'similar_incident_tab_clicked'],
        [:similar_incident_agent_assigned, 'similar_incident_agent_assigned'],
        [:similar_incident_insert_response, 'similar_incident_insert_response'],
        [:similar_incident_suggestion_clicked, 'similar_incident_suggestion_clicked'],
        [:similar_incident_agent_vote, 'similar_incident_agent_vote']
    ]
    SUGGESTION_TYPE_BY_API_PARAMS = Hash[SUGGESTION_TYPES.map { |i| [i[0], i[1]] }]
    SUGGESTION_TYPE_BY_NAME = Hash[SUGGESTION_TYPES.map { |i| [i[2], i[1]] }]
    SUGGESTION_NAME_BY_TOKEN = Hash[SUGGESTION_TYPES.map { |i| [i[1], i[2]] }]
    SUGGESTION_NAME_BY_TYPE = Hash[SUGGESTION_TYPES.map { |i| [i[2], i[4]] }]
    FEEDBACK_TYPE_BY_TOKEN = Hash[FEEDBACK_TYPES.map { |i| [i[0], i[1]] }]
    SI_FEEDBACK_TYPE_BY_TOKEN = Hash[FEEDBACK_TYPES_SIMILAR_INCIDENTS.map { |i| [i[0], i[1]] }]
    EVENT_SOURCE = 'freshservice::portal'
    PRODUCT = 'freshservice'
    ACTION_FEATURES = %w(fetch_similar_ticket_suggestions fetch_similar_ticket_details).deep_freeze
    SIMILAR_TICKET_PRELOAD_ASSOCIATIONS = [:minor_tickets, :itil_problems]
  end

  module Freddy
    include Constants

    def feedback_api(args)
      @user_id = args[:current_user_id]
      ticket_id = Account.current.tickets.find_by(id: args[:ticket_id])&.display_id
      args[:feedback_obj]&.each do |suggestion_type, value|
        perform_feedback(ticket_id, Account.current.id, suggestion_type, value)
      end
      'Successfully added feedback'
    end

    # todo cleanup
    def get_freddy_similar_incident_suggestions(account_id, ticket_id)
      response = nil
      newrelic_begin_rescue({'api' => 'SIMILAR_INCIDENT_SUGGESTION_API'}) do
        response = response_from_api(account_id, { account_id: account_id, ticket_id: ticket_id.to_s }, { 'api_type' => :similar_incidents_suggestions_path, 'method' => :post } )
      end
      response.present? ? JSON.parse(response) : {}
    end

    def get_similar_ticket_suggestions(account_id, ticket, catalog_item_ids)
      params_hash = similar_ticket_suggestions_request_body(ticket)
      params_hash.merge!({catalog_item_ids: catalog_item_ids}) unless catalog_item_ids.nil?
      response = MlServiceProxy.new(url: request_url(:similar_tickets_suggestions_path), request_method: :post, body: params_hash, additional_headers: additional_headers).call
      Rails.logger.info "Similar Tickets ML response :: #{response.body}"
      response
    end

    private

    def perform_feedback(ticket_id, account_id, suggestion_type, suggestion_feedback_obj)

      case SUGGESTION_TYPE_BY_API_PARAMS[suggestion_type]
      when SUGGESTION_TYPE_BY_NAME['similar_incidents']
        perform_similar_incident_feedback(ticket_id, account_id, suggestion_feedback_obj)
      end
    end

    def perform_similar_incident_feedback(ticket_id, account_id, event_type)
      obj = common_feedback_payload(account_id)
      obj.merge!( { feedback_type: 'similar_incident_suggest', event_type: event_type['event_type'], feature_name: 'fs_agent_assist_similar_incident', event_data: { 'agent_id' => @user_id }, event_source_data: {}, trace_id: event_type['trace_id']  } )
      if SI_FEEDBACK_TYPE_BY_TOKEN[:similar_incident_agent_vote].include?(event_type['event_type'])
        obj[:is_helpful] = false
        obj[:suggested_id_at_source] = event_type['suggested_ticket_id'] if event_type['suggested_ticket_id']
      elsif SI_FEEDBACK_TYPE_BY_TOKEN[:similar_incident_tab_clicked].exclude?(event_type['event_type'])
        obj[:suggested_id_at_source] = event_type['suggested_ticket_id'] if event_type['suggested_ticket_id']
      end
      newrelic_begin_rescue({'api' => 'SIMILAR_INCIDENT_FEEDBACK_API'}) do
        response_from_api(account_id, obj, {'api_type' => :similar_incidents_feedback_path, 'method' => :post})
      end
    end

    def common_feedback_payload(account_id)
      {
        event_timestamp: DateTime.now.to_s,
        event_source: EVENT_SOURCE,
        product: PRODUCT,
        account_id: account_id
      }
    end

    def response_from_api(account_id, args, api_params)
      request_url = MlServiceConfig[:freddy_advice][:base_path] + MlServiceConfig[:freddy_advice][api_params['api_type']]
      headers = { 'Content-Type' => MlServiceConfig[:freddy_advice][:content_type],
                    'authorization' => "Bearer #{freddy_jwt_token(account_id)}"}
      api_client = ServiceHelpers::ServiceClient.new(headers, args.to_json, api_params['method'], request_url, :freddy_suggestion)
      api_client.make_request
    end

    def freddy_jwt_token(account_id)
      JWT.encode({aud: account_id,  exp: Time.now.to_i + 10.minutes, iat: Time.zone.now.to_i, iss: AppConfig[:app_name].downcase}, MlServiceConfig[:freddy_advice][:secret], 'HS256')
    end

    def request_url(api_type)
      "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][api_type]}"
    end

    def additional_headers
      { 'account-id' => Account.current.id, 'workspace-id' => @item.workspace_id }
    end

    def similar_ticket_suggestions_request_body(ticket)
      {
        account_id: ticket.account_id,
        ticket_id: ticket.display_id,
        ticket_type: ticket.ticket_type,
        subject: ticket.subject,
        description: ticket.description
      }
    end
  end
end
