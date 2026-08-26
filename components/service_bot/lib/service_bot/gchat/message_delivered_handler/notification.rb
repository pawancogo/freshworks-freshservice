# frozen_string_literal: true

module ServiceBot
  module Gchat
    module MessageDeliveredHandler
      # Persists +ServicebotThread+ for ticket DM notifications using Freshchannel's GChat *thread* resource
      # (+ext_ch_thread_id+), with +ext_ch_msg_id+ as fallback during rollout.
      class Notification < ServiceBot::MessageDeliveredHandler::Notification
        private

        def thread_id
          item = (@params[:item] || {}).with_indifferent_access
          item[ServiceBot::ChannelConstants::GCHAT_EXT_CH_THREAD_ID_KEY].presence || item[:ext_ch_msg_id]
        end
      end
    end
  end
end
