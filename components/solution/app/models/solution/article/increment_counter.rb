# frozen_string_literal: true
module Solution
  class Article
    class IncrementCounter
      ANALYTICS_FEEDBACK_HASH = {
       '1': 'need_more_information',
       '2': 'difficult',
       '3': 'inaccurate',
       '4': 'missing'
     }.with_indifferent_access

      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        return unless article
        case @params[:column_name].to_sym
        when :feedback
          push_article_event_to_central({id: article.id, feedback: feedback_model_properties})
        when :inserted_into_tickets
          increment_inserted_into_tickets
        when :hits, :thumbs_up, :thumbs_down
          increment_column
        end
      end

      private

      def feedback_model_properties
        feedback = {type: @params[:payload][:message]&.map { |key| ANALYTICS_FEEDBACK_HASH[key] }}
        feedback['description'] = @params[:payload][:helpdesk_ticket_description] if @params[:payload][:helpdesk_ticket_description].present?
        feedback
      end

      def increment_column
        article.increment!(@params[:column_name]) unless User.current&.agent?
        push_article_event_to_central({id: article.id, "#{@params[:column_name]}": true})
      end

      def increment_inserted_into_tickets
        article.increment!(:inserted_into_tickets)
        push_article_event_to_central({id: article.id, "#{@params[:column_name]}": @params[:payload][:ticket_id] })
      end

      def push_article_event_to_central(model_properties)
        payload_type = @params[:column_name].to_sym.eql?(:hits) ? 'article_view' : 'article_feedback'
        Solution::Article::PushToCentral.new(article: article, model_properties: model_properties, payload_type: payload_type).call
      end

      def article
        @_article ||= @account.solution_articles.find_by(id: @params[:article_id])
      end
    end
  end
end
