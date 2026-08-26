# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScopePreview
      class ResponseHandler < Channel::DmScopePreview::ResponseHandler
        private

        def notify_others
          NotifyPreviewUser.new(params).call
        end

        def update_channel_hook
          Message::UpdateHook.new(params).call
        end

        def update_channel_with_error_details
          Message::UpdateHook.new(params.tap { |hsh| hsh[:error] = ticket_update_error.dup }).call
        end

        def valid_channel_type?
          params[:channel_type].eql?('ms_teams')
        end
      end
    end
  end
end
