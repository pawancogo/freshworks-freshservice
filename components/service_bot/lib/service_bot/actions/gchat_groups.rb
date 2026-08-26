# frozen_string_literal: true

module ServiceBot
  module Actions
    class GchatGroups < BaseCollabGroups
      private

      def realm
        'gchat'
      end
    end
  end
end
