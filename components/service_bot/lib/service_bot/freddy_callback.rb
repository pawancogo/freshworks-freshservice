# frozen_string_literal: true

module ServiceBot
  module FreddyCallback
    def self.channel_type(params)
      (params[:channel_context][:channel_type] || params[:channel_context][:channel_params][:channelType]).downcase
    end
  end
end
