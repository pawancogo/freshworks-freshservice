# frozen_string_literal: true

module Itil
  class MoveWorkspace < BaseWorker
    sidekiq_options queue: :move_workspace, retry: 0
    attr_accessor :entity_type, :move_ws_params

    def perform(args)
      begin
        set_current_user(args)
        @entity_type = args[:entity_type]
        @move_ws_params = args[:move_ws_params]
        entity_ids = args[:entity_ids]
        items = Account.current.safe_send("#{entity_type.pluralize}").where(display_id: entity_ids)

        items.each do |item|
          move_workspace(item)
        end
      rescue => e
        Rails.logger.error "Error while Moving workspaces for Acc ID #{Account.current.id}: #{e.message} \n #{e.backtrace}"
      end
    end

    private

    def move_workspace(item)
      begin
        item.update(move_ws_params)
      rescue => e
        Rails.logger.error "Error while Moving workspaces Acc ID: #{Account.current.id} for #{entity_type.capitalize} with id #{item.display_id} : #{e.message} \n #{e.backtrace}"
      end
    end
  end
end
