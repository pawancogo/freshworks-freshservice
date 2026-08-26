# frozen_string_literal: true

module Itil
  class Announcement
    class Audience
      def initialize(announcement:)
        @announcement = announcement
      end
      # always return a ActiveRecord::Relation, so that we can chain relations.
      def call
        case @announcement.visible_to
        when :everyone
          everyone
        when :agents_only
          agents_only
        when :requesters_only
          requesters_only
        when :grouped_visibility
          grouped_users
        when :none
          User.none # return User.none so that this returns a `ActiveRecord::Relation`
        end
      end

      def everyone
        Account.current.users.where(active: true, blocked: false).where.not(email: nil).select(:id, :email)
      end

      private

      def agents_only
        everyone.technicians
      end

      def requesters_only
        everyone.contacts
      end

      def grouped_users
        Itil::Announcement::Audience::GroupedUsers.new(announcement: @announcement).call
      end
    end
  end
end
