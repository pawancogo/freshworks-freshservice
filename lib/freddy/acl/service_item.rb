# frozen_string_literal: true

module Freddy
  module Acl
    class ServiceItem
      SUGGESTION_COUNT = 10
      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        Catalog::ItemBlueprint.render_as_hash(items, view: :freddy_acl, root: 'service_items', params: @params)
      end

      private

      def user
        @account.users.find_by(id: @params[:user_id]).make_current
      end

      # in V1 Freddy ACL call, ids will be present in params, in V2 ACL call, service_item_ids will be present in params and ids be present for backward compatibility & empty
      def items
        @account.catalog_items.order(order).active.visible.visible_to_user(user).where(id: @params[:ids].presence || @params[:service_item_ids].presence).limit(SUGGESTION_COUNT)
      end

      def order
        Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, ['field(catalog_items.id, ?)', @params[:ids].presence || @params[:service_item_ids].presence]))
      end
    end
  end
end
