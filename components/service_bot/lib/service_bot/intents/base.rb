# frozen_string_literal: true

module ServiceBot::Intents
  class Base
    include ServiceBot::Freddy::Feedback::Acl
    SUGGESTION_COUNT = 3

    def initialize(args = {})
      @intent_type = args[:intent_type]
      @intent_meta = args[:intent_meta]
      @message = args[:message_text]
      @trace_id = args[:message_id]
      @conversation_id = args[:conversation_id]
      @feedback = args[:feedback].nil? ? true : args[:feedback]
      @limit = args[:limit] || SUGGESTION_COUNT
    end

    private

    def default_message
      {} # channel specific message to be added in channel handler
    end

    # Freddy Feedback methods - start
    # freddy_item_count - total items count suggested by freddy
    # product_item_count - count of final result of items after applying user access control filters
    # suggestion_count - max limit of items needs to show the user
    # it will return true if final result affected by access controlled filters applied by freshservice
    def results_affected_by_acl?(freddy_item_count:, product_item_count:, suggestion_count:)
      @feedback && (product_item_count < freddy_item_count && product_item_count < suggestion_count)
    end
  end
end
