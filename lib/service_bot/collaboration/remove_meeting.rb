# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class RemoveMeeting
      def initialize(params)
        @account = Account.current
        @meeting_id = params[:meeting_id]
      end

      def call
        if meeting_entry.destroy
          Faraday::Response.new(status: 204)
        else
          Faraday::Response.new(status: 500, body: { error: meeting_entry.errors.full_messages } )
        end
      end

      private

      def meeting_entry
        @_meeting_entry ||= Itil::CollabMeeting.find_by(id: @meeting_id)
      end
    end
  end
end
