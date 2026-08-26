# frozen_string_literal: true

module ServiceBot
  module Freddy
    class Feedback
      module Acl
        def send_advise_feedback_to_freddy(source_type, result_items)
          SidekiqWorker.enqueue(ServiceBot::FreddyFeedbackWorker, feedback_data: feedback_payload(source_type, result_items))
        end

        def feedback_payload(source_type, result_items)
          {
            feedback_type: 'advice',
            event_type: 'freshservice-acl-applied',
            event_source: 'freshservice',
            event_source_data: {},
            product: 'freshservice',
            account_id: Account.current.id.to_s,
            group_id: ::Portal.current&.id.to_s,
            message_id: @trace_id || @freddy_trace_id,
            conversation_id: @conversation_id,
            is_helpful: nil,
            event_data: event_data(source_type, result_items)
          }
        end

        def event_data(source_type, result_items)
          source_type.eql?(:hybrid) ? hybrid_event_data(result_items) : default_event_data(source_type, result_items)
        end

        def hybrid_event_data(result_items)
          { articles: result_items[:solution_articles], service_items: result_items[:service_items] }
        end

        def default_event_data(source_type, result_items)
          { source_type => result_items.ids.map { |id| { id_at_source: id } } }
        end
      end
    end
  end
end
