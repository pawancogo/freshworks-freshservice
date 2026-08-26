# frozen_string_literal: true

module ServiceBot
  module Gchat
    # Strips thumbs / raise-ticket actions from the original solution card after feedback,
    # via FreshConnect PUT …/ext-messages/:stream_id (same +stream_id+ as +ext_ch_msg_id+ on MESSAGE_DELIVERED).
    class FeedbackMessageUpdater
      LOG_PREFIX = '[ServiceBot::Gchat::FeedbackMessageUpdater]'
      FEEDBACK_ACTION_FRAGMENT = 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK'
      GCHAT_RESOURCE_PREFIX = %r{\Aspaces/[^/]+/messages/}.freeze

      def self.call(channel_context:, trace_id:, group_scope:, disable_raise_ticket: false, experience_params: nil)
        new(
          channel_context: channel_context,
          trace_id: trace_id,
          group_scope: group_scope,
          disable_raise_ticket: disable_raise_ticket,
          experience_params: experience_params
        ).call
      end

      def initialize(channel_context:, trace_id:, group_scope:, disable_raise_ticket:, experience_params:)
        @channel_context = (channel_context || {}).with_indifferent_access
        @trace_id = trace_id
        @group_scope = group_scope
        @disable_raise_ticket = disable_raise_ticket
        @experience_params = experience_params&.with_indifferent_access
      end

      def call
        Rails.logger.debug(
          "#{LOG_PREFIX} start trace_id=#{@trace_id.inspect} group_scope=#{@group_scope.inspect} " \
          "disable_raise_ticket=#{@disable_raise_ticket} has_source_message=#{source_message.present?}"
        )
        if Current::PartnerMigration.partner_migration_enabled?
          Rails.logger.info("#{LOG_PREFIX} skip_partner_migration trace_id=#{@trace_id.inspect}")
          return
        end
        stream_id = source_stream_id
        if stream_id.blank?
          Rails.logger.info("#{LOG_PREFIX} skip_no_stream_id trace_id=#{@trace_id.inspect}")
          return
        end

        Rails.logger.debug("#{LOG_PREFIX} stream_id present trace_id=#{@trace_id.inspect} stream_id=#{stream_id.inspect}")

        stripped = strip_cards_from_source_message
        if stripped.blank?
          Rails.logger.info("#{LOG_PREFIX} skip_no_cards trace_id=#{@trace_id.inspect}")
          return
        end

        cards = stripped['cards']
        Rails.logger.debug(
          "#{LOG_PREFIX} stripped_body trace_id=#{@trace_id.inspect} cards_count=#{Array(cards).size}"
        )

        payload = update_payload(stream_id, stripped)
        Rails.logger.debug(
          "#{LOG_PREFIX} update_message trace_id=#{@trace_id.inspect} stream_id=#{stream_id.inspect} " \
          "realm_workspace_id=#{payload[:realm_workspace_id].inspect} reference_id=#{payload[:reference_id].inspect} " \
          "group_scope=#{@group_scope.inspect}"
        )
        ServiceBot::Actions::UpdateMessage.new(payload: payload).call
        Rails.logger.debug("#{LOG_PREFIX} update_message_done trace_id=#{@trace_id.inspect} stream_id=#{stream_id.inspect}")
      rescue StandardError => e
        Rails.logger.error(
          "#{LOG_PREFIX} #{e.class}: #{e.message} trace_id=#{@trace_id.inspect}"
        )
      end

      private

      def source_stream_id
        msg = source_message
        return if msg.blank?

        raw = msg[:name]
        return raw if raw.blank?

        raw.to_s.sub(GCHAT_RESOURCE_PREFIX, '')
      end

      def source_message
        @experience_params&.dig(:action_block, :payload, :message)
      end

      def strip_cards_from_source_message
        msg = source_message&.deep_dup
        if msg.blank?
          Rails.logger.debug("#{LOG_PREFIX} strip_cards no_message trace_id=#{@trace_id.inspect}")
          return
        end
        msg = msg.deep_stringify_keys if msg.respond_to?(:deep_stringify_keys)

        wrappers = card_wrappers_from_message(msg)
        Rails.logger.debug(
          "#{LOG_PREFIX} strip_cards wrappers=#{wrappers.size} cardsV2=#{msg['cardsV2'].present?} " \
          "cards=#{msg['cards'].present?} trace_id=#{@trace_id.inspect}"
        )
        return if wrappers.blank?

        wrappers.each { |w| strip_card_wrapper!(w) }
        compact_empty_sections!(wrappers)
        build_gchat_body(wrappers)
      end

      def card_wrappers_from_message(message)
        if message['cardsV2'].present?
          Array(message['cardsV2'])
        elsif message['cards'].present?
          Array(message['cards'])
        else
          []
        end
      end

      def strip_card_wrapper!(wrapper)
        card = wrapper[:card]
        return if card.blank?

        sections = card[:sections]
        return if sections.blank?

        Array(sections).each do |section|
          widgets = section[:widgets]
          next if widgets.blank?

          section['widgets'] = filter_widgets(Array(widgets))
        end
      end

      def filter_widgets(widgets)
        widgets.each_with_object([]) do |widget, acc|
          next unless widget.is_a?(Hash)

          bl = widget[:buttonList]
          if bl.present?
            kept = filter_button_list_widget(bl)
            next if kept.blank?

            acc << widget.merge('buttonList' => kept)
          else
            acc << widget
          end
        end
      end

      def filter_button_list_widget(button_list)
        buttons = button_list[:buttons]
        return if buttons.blank?

        kept = Array(buttons).filter_map { |b| filter_button(b) }
        return if kept.empty?

        button_list.stringify_keys.except('buttons').merge('buttons' => kept)
      end

      def filter_button(button)
        return button unless button.is_a?(Hash)

        b = button.with_indifferent_access
        url = b.dig(:onClick, :openLink, :url)
        if url.present?
          return nil if @disable_raise_ticket && ServiceBot::Gchat::RaiseTicketPortalUrl.raise_ticket_link?(url)

          return button
        end

        action = b.dig(:onClick, :action, :function)
        return button if action.blank?

        if feedback_action?(action)
          Rails.logger.debug(
            "#{LOG_PREFIX} filter_button drop_feedback action=#{action.inspect} trace_id=#{@trace_id.inspect}"
          )
          return nil
        end

        button
      end

      def feedback_action?(action)
        action.to_s.include?(FEEDBACK_ACTION_FRAGMENT)
      end

      def compact_empty_sections!(wrappers)
        wrappers.each do |wrapper|
          card = wrapper['card'] || wrapper[:card]
          next if card.blank?

          sections = card['sections'] || card[:sections]
          next if sections.blank?

          card['sections'] = Array(sections).reject do |section|
            widgets = section['widgets'] || section[:widgets]
            widgets.blank?
          end
        end
      end

      def build_gchat_body(wrappers)
        cards = wrappers.filter_map { |w| normalize_card_for_body(w) }
        cards.reject! do |c|
          sections = c.dig('card', 'sections')
          sections.blank?
        end
        return if cards.empty?

        { 'text' => '', 'cards' => cards }
      end

      def normalize_card_for_body(wrapper)
        h = wrapper.stringify_keys
        if h['card'].present?
          out = { 'card' => h['card'] }
          out['cardId'] = h['cardId'] if h['cardId'].present?
          out
        else
          { 'card' => h }
        end
      end

      def update_payload(stream_id, gchat_body)
        payload = {
          is_markdown: false,
          body: { 'GCHAT' => gchat_body },
          realm: 'gchat',
          realm_workspace_id: @channel_context[:realm_workspace_id],
          stream_id: stream_id,
          reference_id: @channel_context[:reference_id]
        }
        if @group_scope
          payload[:realm_thread_id] = @channel_context[:channel_thread_id]
          payload[:group_id] = @channel_context[:group_id]
        else
          payload[:user_email] = @channel_context[:user_email]
          payload[:realm_thread_id] = @channel_context[:channel_thread_id]
        end
        payload.compact
      end
    end
  end
end
