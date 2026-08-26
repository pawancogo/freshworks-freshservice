# frozen_string_literal: true
module Vendors
  module Services
    class PublicInterface
      def vendors_name_by_id(item_ids)
        load_vendors(item_ids: item_ids).pluck(:id, :name).to_h
      end

      private

      def load_vendors(item_ids:, current_account: Account.current)
        current_account.itil_vendors.where(id: item_ids)
      end
    end
  end
end
