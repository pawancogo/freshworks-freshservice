# frozen_string_literal: true

module Ticket
  class EmailTicketHelper
    class << self
      def get_ticket_hash_from_redis(account, message_id)
        WorkspaceStrategies::Helpers::EmailTicket.fetch(:get_ticket_details_from_redis, account: account, message_id: message_id)
      end

      def get_ws_ticket_ids_and_level_from_redis(account, message_id, workspace_id)
        redis_hash = get_ticket_hash_from_redis(account, message_id)
        acc_level_thread = redis_hash.key?('default')
        [extract_ticket_ids_from_hash(redis_hash, workspace_id), acc_level_thread]
      end

      def get_ticket_hash_and_level_from_redis(account, message_id)
        redis_hash = get_ticket_hash_from_redis(account, message_id)
        acc_level_thread = redis_hash.key?('default')
        [redis_hash, acc_level_thread]
      end

      def extract_latest_msg_id_from_hash(ticket_hash, workspace_id)
        return nil if ticket_hash.blank?
        ticket_str = ticket_hash.fetch(workspace_id, ticket_hash['default'] || "")
        extract_latest_msg_id_from_ticket_str(ticket_str)
      end

      def extract_ticket_ids_from_hash(ticket_hash, workspace_id)
        return [] if ticket_hash.blank?
        ticket_str = ticket_hash.fetch(workspace_id.to_s, ticket_hash['default'] || "")
        extract_ids_from_ticket_str(ticket_str)
      end

      def extract_ids_from_ticket_str(ticket_str)
        return [] if ticket_str.blank?
        ticket_str.split(':').first.split(',')
      end

      def extract_latest_msg_id_from_ticket_str(ticket_str)
        ticket_str.split(':').last
      end

      def set_ticket_hash_with_message_id(account, ticket_key, ticket_list, workspace_id: nil, latest_msg_id: nil, acc_level_thread: false)
        WorkspaceStrategies::Helpers::EmailTicket.fetch(
          :set_ticket_value_for_message_id,
          account: account,
          ticket_key: ticket_key,
          ticket_list: ticket_list,
          latest_msg_id: latest_msg_id,
          workspace_id: workspace_id,
          acc_level_thread: acc_level_thread
        )
      end
    end
  end
end
