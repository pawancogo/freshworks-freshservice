# frozen_string_literal: true
# To self pick, assign to agent actions

module Itil
  module BulkActions
    class AssignItilItemsWorker < BaseWorker
      sidekiq_options queue: :itil_items_bulk_actions, retry: 0

      def perform(args)
        begin
          set_current_user(args)
          entity_type = args[:entity_type]
          entity_ids = args[:entity_ids]
          @items = Account.current.safe_send(entity_type).where(display_id: entity_ids)
          owner_id = args[:owner_id]
          group_id = args[:group_id]
          @items.each do |item|
            update_itil_item(item, owner_id, group_id)
          end
        rescue => e
          Rails.logger.error "Error while updating Itil Items with Account id #{Account.current.id}: #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end

      private

      def update_itil_item(item, owner_id, group_id)
        begin
          group_id && item.group_id = group_id
          item.owner_id = owner_id
          item.save!
        rescue => e
          Rails.logger.error "Error while updating Itil Item with acc: #{Account.current.id} and id #{item.display_id} : #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end
    end
  end
end
