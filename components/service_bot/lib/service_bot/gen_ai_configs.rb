# frozen_string_literal: true
module ServiceBot
  module GenAiConfigs
    def self.enable_flags
      if Account.current.gchat_conversational_va_exai_enabled?
        [:servicebot_chatgpt, :conversational_support_in_slack_channel, :conversational_support_in_msteams_channel, :conversational_support_in_gchat_channel, :multiturn_support_in_slack_channel, :slack_dm_thread_support, :virtual_agent_v3].each do |feature_flag|
          Account.current.send("enable_#{feature_flag}!")
        end
      else
        [:servicebot_chatgpt, :conversational_support_in_slack_channel, :conversational_support_in_msteams_channel, :multiturn_support_in_slack_channel, :slack_dm_thread_support, :virtual_agent_v3].each do |feature_flag|
          Account.current.send("enable_#{feature_flag}!")
        end
      end
    end

    def self.update_freddy_configs(va_summarized:)
      config = Account.current.configs.freddy || Account.current.configs.new(config_type: ::Config::TYPES[:freddy])
      freddy_config = config.config || {}
      config.update(config: freddy_config.deep_merge(va_summarize: va_summarized).with_indifferent_access)
    end
  end
end
