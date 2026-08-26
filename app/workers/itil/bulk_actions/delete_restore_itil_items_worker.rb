# frozen_string_literal: true
# To delete-multiple, restore-multiple

module Itil
  module BulkActions
    class DeleteRestoreItilItemsWorker < BaseWorker
      sidekiq_options queue: :itil_items_bulk_actions, retry: 0

      def perform(args)
        begin
          set_current_user(args)
          entity_type = args[:entity_type]
          entity_ids = args[:entity_ids]
          delete_or_restore = args[:delete_or_restore]
          @items = Account.current.safe_send(entity_type).where(display_id: entity_ids)
          @items.each do |item|
            update_itil_items(item, delete_or_restore)
          end
        rescue => e
          Rails.logger.error "Error while delete/restore Itil Items: #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end

      private

      def update_itil_items(item, delete_or_restore)
        begin
          item.update(deleted: delete_or_restore)
        rescue => e
          Rails.logger.error "Error while delete/restore Itil Items with account id #{Account.current.id} and id #{item.display_id} : #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end
    end
  end
end
