# frozen_string_literal: true
module Freddy
  module Acl
    class Group
      def initialize(params:)
        @params = params
        @account = Account.current
        @user_id = @params[:user_id]
        @group_ids = @params[:ids]
      end

      def call
        {group_ids: accessible_groups}
      end

      private

      def user
        @account.users.find(@user_id).make_current
      end

      def accessible_groups
        @group_ids & user.accessible_groups(:manage_tickets)
      end
    end
  end
end
