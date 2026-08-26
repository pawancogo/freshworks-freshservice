# frozen_string_literal: true

module Csat
  class SurveyMatcher < ::ApplicationService
    include SurveyServHelper
    include SurveyTriggerFetcher
    include TriggerConditionProcessor
    include ChannelServiceHelper

    attr_reader :action, :ticket, :changes, :send_while, :account_id, :transaction_id

    def initialize(action:, params: {})
      @action = action
      @account_id = current_account.id
      @ticket = params[:evaluate_on] || current_account.tickets.find_by(id: params[:entity_id])
      @changes = params[:changes]
      @send_while = params[:send_while]
      @migrated_survey_data = {}
      set_current_workspace(params[:workspace_id])
    end

    def call
      survey_trigger = fetch_matched_survey if ticket

      Rails.logger.info(
        "Csat::SurveyMatcher #{survey_trigger ? 'matched' : 'no match for'} survey_trigger " \
        "with id:: #{survey_trigger&.id} for ticket_id:: #{ticket&.display_id} " \
        "with changes:: #{changes}, send_while:: #{send_while}, account_id: #{account_id}"
      )

      @transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}" if survey_trigger
      # remove suryey trigger when event not matched
      if ticket && send_while.blank? && !survey_trigger && ticket.survey_trigger_info.present? && ticket.schema_less_ticket.present?
        ticket.survey_trigger_info = {}
        ticket.schema_less_ticket.update_columns(text_tc05: ticket.schema_less_ticket.text_tc05)
      end

      # Return if survey_trigger is not present
      return unless survey_trigger

      return survey_trigger, transaction_id if send_while.present?
      execute_adhoc_trigger(survey_trigger) # if event condition matches trigger event will be sent
    end

    def self.survey_embed_content(ticket)
      survey_trigger, _transaction_id = fetch_placeholder_survey_trigger(ticket, SurveyTrigger::PLACE_HOLDER)
      email_embed_collector = survey_trigger&.email_embed_collector
      return unless email_embed_collector
      contact = ticket.requester
      language = contact.language
      response = ::Csat::SurveyService.call(action: :email_embed, params: { survey_id: survey_trigger.survey_id, survey_collector_id: email_embed_collector['id'], language: Constants::SURVEY_SERV_LANAGUAGE_MAP.fetch(language, language) })
      return if response.key?(:success)
      SurveyHelper.render_content_for_placeholder({ ticket: ticket,
                                       survey: nil,
                                       token: nil,
                                       surveymonkey_survey: nil,
                                       csat_survey_email_embed_content: response['email_embed_code']
                                      })
    rescue StandardError => e
      Rails.logger.error "Ticket preview notification #{Account.current.id}  : Error while trying to fetch csat survey email embed content: #{e.inspect} #{e.backtrace.join("\n\t")}"
      nil
    end

    def self.satisfaction_survey_embed_content(ticket)
      email_embed_code = survey_email_embed_code(ticket: ticket)
      return if email_embed_code.blank?
      SurveyHelper.render_content_for_placeholder({ ticket: ticket,
                                       survey: nil,
                                       token: nil,
                                       surveymonkey_survey: nil,
                                       csat_survey_email_embed_content: email_embed_code
                                      })
    end

    def self.survey_email_embed_code(ticket:, note: nil, send_while: SurveyTrigger::PLACE_HOLDER, reply: false)
      survey_trigger, transaction_id = fetch_placeholder_survey_trigger(ticket, send_while)
      email_embed_collector = survey_trigger&.email_embed_collector
      return unless email_embed_collector
      contact = ticket.requester
      error_log_params = { account_id: Account.current.id, survey_id: survey_trigger.survey_id, ticket_id: ticket.display_id, transaction_id: transaction_id }
      begin
        Retryable.execute(
          max_attempts: 2,
          error_classes: [Faraday::TimeoutError],
          error_log_params: error_log_params
        ) do
          response = ::Csat::SurveyService.call(action: :adhoc_survey_trigger, params: { request_body: fetch_embed_request_body(ticket, note, transaction_id, reply), survey_id: survey_trigger.survey_id, channel_id: email_embed_collector['id'], contact_id: contact.id.to_s })
          return '' if response.key?(:success)
          Rails.logger.info "Survey Serv Email Embed Adhoc trigger invoked for account:: #{Account.current.id}, survey:: #{survey_trigger.survey_id}, survey_trigger_id:: #{survey_trigger.id}, ticket_id:: #{ticket.display_id}, channel_type:: #{email_embed_collector['type']}, channel_id:: #{email_embed_collector['id']}, contact_id:: #{contact.id}, transaction_id:: #{transaction_id}"
          response['email_embed_code']
        end
      rescue StandardError => e
        Rails.logger.error "Ticket Email notification #{Account.current.id}  : Error while trying to fetch csat survey email embed content after retries: #{e.inspect} #{e.backtrace.join("\n\t")}"
        ''
      end
    end

    def self.can_send?(ticket)
      (ticket.requester && !ticket.requester.agent?) || Account.current.agent_survey?
    end

    private

    def self.fetch_placeholder_survey_trigger(ticket, send_while)
      return unless can_send?(ticket)
      ::Csat::SurveyMatcher.call(action: :fetch_matched_survey, params: { evaluate_on: ticket, send_while: send_while })
    end

    def self.fetch_embed_request_body(ticket, note, transaction_id, reply)
      language = reply ? ticket.requester.language : I18n.locale.to_s
      request_body = {
        'sync' => true,
        'transaction_id' => transaction_id,
        'language' => Constants::SURVEY_SERV_LANAGUAGE_MAP.fetch(language, language),
        'channel_context': { 'custom_domain' => "#{Constants::HTTPS}://#{ticket.portal_host}" },
        'transaction_context' => { ticket_id: ticket.id, agent_id: ticket.responder_id, group_id: ticket.group_id, workspace_id: ticket.workspace_id }
      }
      request_body['transaction_context'][:note_user_id] = note.user_id if note
      request_body
    end

    def execute_adhoc_trigger(survey_trigger)
      fetch_survey_data(survey_trigger)
      contact_ids = collect_contact_ids(survey_trigger)
      contact_ids.each do |contact_id|
        survey_trigger.channels.each do |channel|
          next if channel['type'].eql?(Constants::EMAIL_EMBED_CHANNEL)
          process_channel(survey_trigger.survey_id, channel['id'], channel['type'], contact_id)
          Rails.logger.info "Survey Serv Adhoc trigger invoked for account:: #{Account.current.id}, survey:: #{survey_trigger.survey_id}, survey_trigger_id:: #{survey_trigger.id}, ticket_id:: #{ticket.display_id}, channel_type:: #{channel['type']}, channel_id:: #{channel['id']}, contact_id:: #{contact_id}, transaction_id:: #{transaction_id}"
        end
      end
      return unless (survey_trigger.audience.include?('requester') && contact_ids.include?(ticket.requester.id)) && survey_trigger.portal_collector.present?
      # for support portal use case, map ticket to survey trigger once adhoc trigger API call has been triggered
      ticket.survey_trigger_info = { transaction_id: transaction_id, survey_trigger_id: survey_trigger.id, survey_id: survey_trigger.survey_id, portal_collector_id: survey_trigger.portal_collector.dig('id') }
      save_without_callbacks(ticket.schema_less_ticket)
    end

    def collect_contact_ids(survey_trigger)
      audience_list = survey_trigger.audience
      audience_list.flat_map do |audience|
        user_ids = fetch_user_ids(audience)
        user_ids&.select { |user_id| user_complies_with_regulation?(survey_trigger, user_id) }
      end.uniq.compact
    end

    def fetch_user_ids(audience)
      case audience
      when 'requester'
        [ticket.requester.id] if (ticket.requester && !ticket.requester.agent?) || current_account.agent_survey?
      when 'requested_for'
        [ticket.requested_for] if ticket.service_request?
      else
        handle_custom_field(audience)
      end
    end

    def user_complies_with_regulation?(survey_trigger, user_id)
      survey_regulate = survey_trigger.regulate
      return true if survey_regulate.blank?

      regulate_config_count = survey_regulate['count'].to_i
      return true unless regulate_config_count.positive? && regulate_config_count != 1

      redis_key = regulate_survey_trigger_key(survey_trigger, user_id)
      redis_value = regulate_migration_support(survey_trigger, redis_key, user_id)
      if redis_value.nil?
        # returns true implicitly
        BaseRedis.set_key_and_expiry(redis_key, 0, survey_regulate['expiry'].to_f.days.seconds.to_i)
      else
        # returns true when incremented value is modulo of regulate_count, otherwise false
        BaseRedis.incr_key(redis_key) % regulate_config_count == 0
      end
    end

    def regulate_migration_support(survey_trigger, survey_trigger_redis_key, user_id)
      redis_value = BaseRedis.get_key(survey_trigger_redis_key)
      return redis_value if redis_value.present?
      survey_data = @migrated_survey_data[survey_trigger.survey_id]
      return if survey_data.blank?
      product_meta_survey_id = survey_data.dig('meta', 'product_meta', 'survey_id')
      return if product_meta_survey_id.blank?
      regulated_key = regulate_survey_key(product_meta_survey_id, user_id)
      regulated_value = BaseRedis.get_key(regulated_key)
      return if regulated_value.blank?
      regulated_expiry = BaseRedis.get_expiry(regulated_key)
      # map survey regulation to trigger
      BaseRedis.set_key_and_expiry(survey_trigger_redis_key, regulated_value.to_i, regulated_expiry)
      regulated_value
    end

    def fetch_survey_data(survey_trigger)
      @migrated_survey_data[survey_trigger.survey_id] = begin
        response = SurveyService.call(action: :show, params: { survey_id: survey_trigger.survey_id, workspace_id: survey_trigger.survey_info['workspace_id'] })
        response[:survey] if response.key?(:survey)
      end
    end

    def regulate_survey_trigger_key(survey_trigger, user_id)
      Redis::RedisKeys::REGULATE_SURVEY_TRIGGER_CONFIG % {account_id: current_account.id, survey_trigger_id: survey_trigger.id, user_id: user_id }
    end

    def regulate_survey_key(survey_id, user_id)
      Redis::RedisKeys::REGULATE_SURVEY_CONFIG % {account_id: current_account.id, survey_id: survey_id, user_id: user_id }
    end

    def handle_custom_field(audience)
      lookup_field_name = audience.gsub(/^cf_/, '') + "_#{current_account.id}"
      lookup_field = ticket.workspace.memoized_all_ticket_fields_by_name[lookup_field_name]
      return unless lookup_field

      case lookup_field['field_type']
      when 'custom_lookup' # Single value lookup
        [ticket.ticket_additional_data[lookup_field.prefered_ff_col]]
      when 'custom_multi_lookup' # Multi-value lookup
        ticket.multi_select_values&.multi_dropdown_data&.dig(lookup_field.prefered_ff_col) || []
      else
        [] # Default to empty array if field type is unrecognized
      end
    end

    def process_channel(survey_id, channel_id, channel_type, contact_id)
      adhoc_req_body = request_body(channel_type)
      Rails.logger.info(
        "Csat::SurveyMatcher adhoc trigger call for account_id: #{account_id}, survey_id: #{survey_id}, channel_id: #{channel_id}, contact_id: #{contact_id}, adhoc_req_body: #{adhoc_req_body}"
      )
      SurveyService.call(action: :adhoc_survey_trigger, params: { request_body: adhoc_req_body, survey_id: survey_id, channel_id: channel_id, contact_id: contact_id, worker: true })
    end

    def request_body(channel_type)
      {
        'transaction_id': transaction_id,
        'transaction_context': { ticket_id: ticket.id, agent_id: ticket.responder_id, group_id: ticket.group_id, workspace_id: ticket.workspace_id },
      }.tap do |hsh|
        hsh['channel_context'] = { 'custom_domain' => "#{Constants::HTTPS}://#{ticket.portal_host}", 'email': get_email_channel_config_info(ticket.reply_email_config) } if channel_type == Constants::EMAIL_CHANNEL
      end
    end

    def set_current_workspace(display_id)
      ticket.workspace.make_current and return if send_while.present?
      current_account.workspaces_from_cache_by_display_ids[display_id].make_current
    end

    def save_without_callbacks(record)
      if record.persisted?
        changed_attrs = record.changes.transform_values { |(_old, new_val)| new_val }
        record.class.where(record.class.primary_key => record.send(record.class.primary_key)).update_all(changed_attrs) if changed_attrs.present?
      else
        attrs = record.attributes.except(record.class.primary_key).compact
        record.class.insert(attrs)
      end
    end
  end
end
