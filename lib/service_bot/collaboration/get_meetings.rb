# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class GetMeetings
      def initialize(params)
        @account = Account.current
        @context = params[:context]
        @tool = params[:tool]
        @context_id = params[:context_id]
      end

      def call
        meeting_entry.present? ?  Faraday::Response.new(status: :ok, body: { meetings: [meeting_details] } ) : Faraday::Response.new(status: 204)
      end

      private

      def meeting_details
        Itil::CollabMeetingBlueprint.render_as_hash(meeting_entry, view: :meeting_notification)
      end

      def meeting_entry
        @_meeting_entry ||= begin
          context_item = @account.safe_send(@context).find_by(display_id: @context_id)
          context_item.meeting
        end
      end
    end
  end
end
