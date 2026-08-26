# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module DeepLinkUrlHelper
        def self.message_tab_url
          "https://teams.microsoft.com/l/chat/0/0?users=28:#{SERVICE_BOT_CONFIG[:msteams][:client_id]}"
        end
      end
    end
  end
end
