# frozen_string_literal: true
module ServiceBot::Intents
  class Intent
    include ServiceBot::Helpers::TranslationsHelper
    include ServiceBot::Freddy::Feedback::Acl
    attr_accessor :intent_meta, :message, :message_html, :query_text
    attr_accessor :reponse

    def initialize(args)
      default_text = I18n.t('answer_bot.default_text')
      @intent_meta = args[:intent_meta]
      @message = args[:message] || default_text
      @response_hash = {}
      @query_text =  args[:query]
      @keyword_query = args[:keyword_query] || @query_text
      @trace_id = args[:freddy_trace_id] || args[:conversation_id]
      @nlu_intent = args[:nlu_intent]
    end

    def build_response
      construct_response_data
      @response_hash[:version] = response_version
      ServiceBot::ResponseBuilder.build({type: response_type, user_message: @message, data: @response_hash })
    end

    # This method is overriden in multiple intent classes each implementing their own behavior. In case of no implementation, the @message attribute value will be sent as message to user.
    def construct_response_data
    end

    def response_version
      # This is the SDK version used by Freshchannel to process the Adaptive Card template.
      ServiceBot::Constants::DEFAULT_TEMPLATE_VERSION
    end

    def current_account
      Account.current
    end

    def response_type
      return @response_hash[:response_type] if @response_hash.key?(:response_type)
      @response_hash[:values].present? ? :card : :text
    end

    private

    # item_count_freddy - total items count suggested by freddy
    # results_size - count of final result of items after applying user access control filters
    # suggestion_count - max limit of items needs to show the user
    # it will return true if final result affected by access controlled filters applied by freshservice
    def results_affected_by_acl?(item_count_freddy, results_size, suggestion_count)
      (item_count_freddy >= suggestion_count) ? results_size < suggestion_count : results_size < item_count_freddy
    end
  end
end
