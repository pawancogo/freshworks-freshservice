# frozen_string_literal: true
module ConfigItems
  module Services
    class PublicInterface
      # itsm_tech_backlog - FS-311096
      def config_items_name_by_id(item_ids)
        load_config_items(item_ids: item_ids).pluck(:id, :name).to_h
      end

      private

      def load_config_items(item_ids:, current_account: Account.current)
        current_account.config_items.where(id: item_ids)
      end
    end
  end
end
