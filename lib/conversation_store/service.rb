# frozen_string_literal: true

module ConversationStore
  class Service < ::ApplicationService
    include ConversationStore::Constants

    def initialize(action:, conv_id: nil, msg_id: nil, conv: nil, msg: nil, options: {})
      @action = action
      @conv_id = conv_id
      @msg_id = msg_id
      @conv = conv
      @msg = msg
      @options = options
      @account_id = Account.current.id
    end

    def call
      safe_send(@action)
    end

    private

    def create_conversation
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id },
        method: :post,
        body: build_conv_body
      )
    end

    def create_message
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id, conversation_id: @conv_id },
        method: :post,
        body: build_msg_body,
        params: query_params
      )
    end

    def fetch_message
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id, conversation_id: @conv_id, message_id: @msg_id },
        method: :get
      )
    end

    def delete_conversation
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id, conversation_id: @conv_id },
        method: :delete
      )
    end

    def delete_message
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id, conversation_id: @conv_id, message_id: @msg_id },
        method: :delete
      )
    end

    def delete_account
      handle_request(
        url: ENDPOINTS[@action] % { account_id: @account_id },
        method: :delete
      )
    end

    def handle_request(url:, method:, body: nil, params: nil)
      response = CdsProxy.new(url: url, request_method: method, body: body, conv_scoper: conv_scoper, params: params).call
      handle_response(response)
    end

    def handle_response(response)
      return response if response.success?

      log_failure(response)
      response.status.between?(400, 499) ? response : raise(StandardError.new(:service_unavailable))
    end

    def log_failure(response)
      Rails.logger.tagged('CDS-PLATFORM-ERROR') { Rails.logger.info("acc: #{Account.current.id}, body: #{response.body}") }
    end

    def build_account_body
      {
        id: Account.current.id,
        created_by_product: 'freshservice',
        organisation_id: Account.current.id,
        conversation_config: {
          form_mappings: {
            NOTE_TRANSLATION_SCOPE.to_sym => {
              conversation: CONVERSATION_STORE_CONFIG[:helpdesk_notes][:conversation_form_id],
              message: CONVERSATION_STORE_CONFIG[:helpdesk_notes][:message_form_id]
            }
          }
        }
      }
    end

    def build_msg_body
      {
        message_body: @options[:translated_body_html],
        source: 'portal',
        status: CONVERSATION_STATUS[:closed],
        product_created_at: format_time(Account.current.created_at),
        created_by_user: @msg.user_id,
        created_by_user_type: CREATED_BY_USER_TYPE[:agent],
        created_by_product: 'freshservice',
        fields: {
          note_id: @msg.id,
          locale: @msg.translated_lang,
          ticket_id: @msg.notable_id,
          created_at: format_time(@msg.created_at)
        }
      }
    end

    def build_conv_body
      {
        product_created_at: format_time(Account.current.created_at),
        created_by_user: @conv.requester_id,
        created_by_user_type: CREATED_BY_USER_TYPE[:agent],
        created_by_product: 'freshservice',
        context_id: @conv.id,
        context_type: 'ticket',
        conversation_status: @conv.status,
        source: 'portal',
        fields: {
          ticket_id: @conv.id,
          created_at: format_time(@conv.created_at)
        },
        messages:[
          build_msg_body
        ]
      }
    end

    def query_params
      { 'skip-length-validation': true }
    end

    def format_time(date_time)
      date_time.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ')
    end

    def conv_scoper
      NOTE_TRANSLATION_SCOPE
    end
  end
end
