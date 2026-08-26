# frozen_string_literal: true
class AddCallbackInServiceBotSlackApp < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    slack_app = Integrations::Application.find_by(name: 'service_bot_slack')
    slack_app.options[:after_destroy] = {
      clazz: 'Integrations::Collaboration',
      method: 'remove_all_collaborations'
    }
    slack_app.save
  end

  def self.down
    slack_app = Integrations::Application.find_by(name: 'service_bot_slack')
    slack_app.options.delete(:after_destroy)
    slack_app.save
  end
end
