# frozen_string_literal: true
module Ticket
  module FreddyTicketsHelper
    include Redis::OthersRedis
    include Ticket::FreddyTicketConstants

    private

    def get_redis_key(type)
      Ticket::FreddyTicketConstants::REDIS_KEYS[type.to_sym] % { account_id: Account.current.id, ticket_display_id: params[:id], user_id: User.current.id }
    end

    def copilot_model_properties
      {
        id: User.current.id,
        feature_type: Freddy::CopilotConstants::COPILOT_FEATURES[params[:type]],
        feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[params[:type]],
        copilot_usage_workspace: @ticket.workspace_id,
        module_id: @ticket.id,
        module_name: 'Ticket'
      }
    end

    def push_report_to_central
      return unless !!utilized?(get_redis_key(params[:type]))
      Freddy::GenerativeAi::PushToCentral.new(model_properties: copilot_model_properties).call
      update_utilization(get_redis_key(params[:type]))
    end

    def update_utilization(redis_key)
      BaseRedis.add_to_hash(redis_key, 'utilized', true)
    end

    def utilized?(redis_key)
      BaseRedis.get_value_from_hash_key(redis_key, 'utilized')
    end

    def fetch_options
      summary_type = generate_resolution_notes? ? :resolution : (params[cname][:detailed] ? :detailed : :brief)
      {request_id: request.uuid, summary_type: summary_type, feature_name: feature_type, target_lang: I18n.locale.to_s, regenerate: !!params.dig(cname, :regenerate), native_mobile: is_native_mobile? }
    end

    def intent_options
      {intent_name: feature_type, request_id: request.uuid, action: params[:intent]&.to_sym || action}
    end

    def response_suggester_key
      @response_suggester_key ||= begin
        key_params = {
          account_id: Account.current.id,
          ticket_display_id: ticket_obj.display_id,
          user_id: User.current.id
        }
        key_params[:resolved_ids_hash] = generate_resolved_ids_hash if feature_type == :resolved_similar_tickets_summary
        REDIS_KEYS[feature_type] % key_params
      end
    end

    def generate_resolved_ids_hash
      resolved_ids = params.dig(cname, :resolved_ticket_ids) || []
      Digest::MD5.hexdigest(resolved_ids.sort.join('_'))
    end

    def ticket_summary_view_response
      Ticket::TicketBlueprint.render_as_hash(@ticket, { view: :ticket_summary_view, root: :ticket })
    end

    def cached_response
      @cached_response ||= begin
                             if generate_ticket_summary? && !is_native_mobile?
                               @ticket.summary.presence
                             else
                               BaseRedis.get_full_hash(response_suggester_key)[cache_locale_key]
                             end
                           end
    end

    def get_cached_response
      if generate_ticket_summary? && !is_native_mobile?
        [200, ticket_summary_view_response]
      else
        begin
          parsed_response = JSON.parse(cached_response)
        rescue JSON::ParserError
          parsed_response = { generated_text: cached_response }
        end
        [200, parsed_response]
      end
    end

    def update_redis_key(value)
      BaseRedis.add_to_hash(response_suggester_key, cache_locale_key, value)
      BaseRedis.set_expiry(response_suggester_key, RESPONSE_SUGGESTER_KEY_EXPIRY)
    end

    def delete_redis_key
      remove_others_redis_key(response_suggester_key)
    end

    def cache_locale_key
      Ticket::FreddyTicketConstants.target_language(params[:target_lang] || I18n.locale.to_s)
    end

    def ticket_obj
      raise('Define ticket_obj method in the respective class')
    end

    def generate_article_summary?
      @generate_article_summary ||= current_action?('generate_article_summary')
    end

    def generate_ticket_summary?
      @generate_ticket_summary ||= current_action?('generate_ticket_summary')
    end

    def generate_resolution_notes?
      @generate_resolution_notes ||= current_action?('generate_resolution_notes')
    end

    def reply_suggestion?
      return @reply_suggestion if defined?(@reply_suggestion)
      @reply_suggestion ||= current_action?('reply_suggestion')
    end

    def resolved_similar_tickets_summary?
      @resolved_similar_tickets_summary ||= current_action?('resolved_similar_tickets_summary')
    end

    def feature_type
      @feature_type ||= if generate_article_summary?
        :response_suggester
      elsif resolved_similar_tickets_summary?
        :resolved_similar_tickets_summary
      elsif generate_ticket_summary?
        :ticket_summary
      elsif generate_resolution_notes?
        :ticket_resolution_notes
      elsif reply_suggestion?
        params[:intent]&.to_sym
      end
    end

    def format_error_code(status)
      # handling 401 as 500 due to redirection to login page due to freddy errors
      status.eql?(401) ? 500 : status
    end

    def log_and_render_errors(response)
      Rails.logger.error(response.body)
      NewRelic::Agent.notice_error('Freddy Tickets Controller Errors', {account_id: Account.current.id, error: response.body})
      render_base_error('Unknown exception occurred', format_error_code(response.status))
    end

    def render_insufficient_request
      status, @response_data = [400, {errors: [{message: 'insufficient_context'}]}]
      render '/response', status: status
    end

    def add_conversations_content
      conversations = []
      process_notes(conversations)
      conversations.reverse
    end

    def process_notes(conversations)
      latest_notes = fetch_notes
      latest_notes.each do |note|
        note_content = extract_plain_text(note.note_body.body_html)
        next if note_content.blank?
        break if conversation_limit_reached?(note_content)
        add_note_to_conversations(note_content, note, conversations)
      end
    end

    def conversation_limit_reached?(note_content)
      return false if note_content.blank?
      return true if (@total_bytesize + note_content.bytesize) > Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_BYTESIZE
      false
    end

    def add_note_to_conversations(note_content, note, conversations)
      @total_bytesize += note_content.bytesize
      create_time = note.created_at.strftime('%Y-%m-%d %H:%M:%S')
      conversations << { user_name: note.user.name, user_type: note.user.agent? ? 'agent' : 'requester', private: note.private, created_at: create_time, body: note_content }
    end
  end
end
