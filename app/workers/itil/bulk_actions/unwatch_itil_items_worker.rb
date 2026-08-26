# frozen_string_literal: true

module Itil
  module BulkActions
    class UnwatchItilItemsWorker < BaseWorker
      sidekiq_options queue: :itil_items_bulk_actions, retry: 0

      def perform(args)
        begin
          set_current_user(args)
          watchable_type = args[:watchable_type]
          entity_ids = args[:watchable_id]
          user_id = args[:user_id]
          @items = Itil::Watcher.where(watchable_id: entity_ids, watchable_type: watchable_type.capitalize, user_id: user_id)
          @items.each do |item|
            unwatch_itil_item(item)
          end
        rescue => e
          Rails.logger.error "Error while unwatch Itil Items with account id #{Account.current.id} : #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end

      private

      def unwatch_itil_item(item)
        begin
          item.destroy
        rescue => e
          Rails.logger.error "Error while unwatch Itil Item with account id : #{Account.current.id} and id #{item.watchable_id} : #{e.message} \n #{e.backtrace.join("\n")}"
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
        end
      end
    end
  end
end
