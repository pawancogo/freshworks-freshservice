# frozen_string_literal: true
module Helpdesk
  class PostIncidentReport
    module CentralV2Methods
       extend ActiveSupport::Concern
      private

      def event_info_for_central_v2
        super.tap { |hsh| hsh[:ticket_display_id] = ticket.display_id }
      end
    end
  end
end
