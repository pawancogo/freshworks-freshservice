# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    class BaseIntent
      KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS = {
        solution_article: 'solution_article',
        reference_link: 'reference_link',
        file: 'file'
      }.freeze
      KNOWLEDGE_SOURCE_ANNOTATION_TYPES = KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS.values.freeze

      def initialize(params:)
        @params = params.with_indifferent_access
        @account = Account.current
        @current_user = User.current
      end

      def call
        raise NotImplementedError, "#{self.class} must implement #call"
      end

      private

      # Always from A3 metadata. Not the same as `StreamingMessageHandler#channel_context`, which reads
      # root `params[:channel_context]` after `MessageReceived` merges for Slack posting/redis.
      def metadata_channel_context
        @params.dig(:metadata, :channel_context)&.with_indifferent_access
      end

      def parent_tenant_ticket_id
        @params.dig(:metadata, :parent_tenant_ticket_id)
      end

      # Used by `Slack::MessageReceived` merge (`channel_context:`). Overridden by `StreamingMessageHandler`
      # on Slack intent classes for `MessagePayloadFactory` (merged slice + optional stream id).
      def channel_context
        metadata_channel_context
      end

      def conversation_id
        metadata_channel_context&.dig(:conversation_id).presence || @params[:product_ticket_id].presence
      end

      def ext_channel_id
        mc = metadata_channel_context
        mc&.dig(:ext_channel_id).presence || mc&.dig(:external_group_id).presence
      end

      def parent_thread_id
        mc = metadata_channel_context
        mc&.dig(:channel_thread_id).presence ||
          mc&.dig(:channel_message_id).presence ||
          mc&.dig(:dm_thread_id)
      end

      def markdown_text
        metadata_channel_context&.dig(:markdown_text)
      end

      def annotations
        first_message.dig(:annotations) || []
      end

      def action_annotation
        annotations.find { |annotation| annotation[:type].to_s == 'action' }
      end

      def knowledge_source_annotations
        annotations.any? { |annotation| KNOWLEDGE_SOURCE_ANNOTATION_TYPES.include?(annotation[:type].to_s) }
      end

      def solution_article_ids_from_annotations
        type = KNOWLEDGE_SOURCE_ANNOTATION_TYPE_STRINGS[:solution_article]
        annotations
          .select { |a| a[:type].to_s == type }
          .filter_map { |a| solution_article_id_from_annotation(a).presence }
      end

      def solution_article_id_from_annotation(annotation)
        annotation.dig(:data, :id).presence || annotation.dig(:data, :article_id).presence || annotation[:id_at_source].presence
      end

      def sensitive_solution_articles?
        ids = solution_article_ids_from_annotations
        return false if ids.blank?

        solution_articles(ids).any? { |article| article.external? || private_article?(article) }
      end

      def private_article?(article)
        article.folder&.visibility.to_i > 2
      end

      def solution_articles(ids)
        Account.current.solution_articles
          .exclude_archived_ws
          .order(solution_articles_order_clause(ids))
          .visible_to(User.current)
          .where(id: ids)
      end

      def solution_articles_order_clause(ids)
        Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, ['field(solution_articles.id,?)', ids]))
      end

      def first_message
        @_first_message ||= @params.dig(:intent_params, :messages)&.first&.with_indifferent_access || {}
      end

      # A3 static actions (MS Teams, etc.) attach portal-style rows under the first message.
      def action_annotations
        @_action_annotations ||= Array.wrap(first_message[:action_annotations])
      end

      def system_action_annotation
        return @_system_action_annotation if defined?(@_system_action_annotation)

        @_system_action_annotation = action_annotations.find { |a| a.dig(:meta, :system_action_info).present? }
      end

      def system_action_id
        system_action_annotation&.dig(:meta, :system_action_info, :id)
      end

      def service_item_data
        @_service_item_data ||= (first_message.dig(:service_item_data) || {}).with_indifferent_access
      end

      def form_completion_type
        service_item_data&.dig(:form_completion_type).to_s
      end

      def catalog_item_from_service_item_data
        catalog_id = service_item_data&.dig(:catalog_id)
        return if catalog_id.blank?

        @_catalog_item_from_service_item_data ||= @account.catalog_items.find_by(id: catalog_id)
      end

      # Used in `CreateServiceRequestIntent` to determine if the request is for a private catalog item.
      def catalog_item_id
        body = action_annotation&.dig(:request, :body)
        parsed = parse_json_body(body)
        parsed&.dig(:catalog_id)
      end

      # A3 often returns portal-style HTML; Slack/Teams show tags literally unless we strip.
      def message
        ServiceBot::A3::HtmlToPlainText.sanitize(first_message.dig(:message_content, :content))
      end

      def parse_json_body(body)
        return body.with_indifferent_access if body.is_a?(Hash)
        return body unless body.is_a?(String)

        parsed = JSON.parse(body)
        parsed.is_a?(Hash) ? parsed.with_indifferent_access : parsed
      rescue JSON::ParserError
        nil
      end

      def scope
        @params.dig(:metadata, :channel_context, :scope)
      end

      def group_scope?
        scope.to_s.casecmp('group').zero?
      end

      def dm_scope?
        scope.to_s.casecmp('dm').zero?
      end

      # Slack DM streaming: classic MEE `mee_slack_streaming` or Agent Studio (A3) path.
      def slack_dm_streaming_enabled?
        @account.mee_slack_streaming? || @account.chat_ai_agent_studio_enabled?
      end
    end
  end
end
