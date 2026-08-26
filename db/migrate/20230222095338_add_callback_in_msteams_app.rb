# frozen_string_literal: true
class AddCallbackInMsteamsApp < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    ms_teams_app = Integrations::Application.find_by(name: 'msteams')
    ms_teams_app.options[:after_destroy] = {
      clazz: 'Integrations::Collaboration',
      method: 'remove_all_collaborations'
    }
    ms_teams_app.save
  end

  def self.down
    ms_teams_app = Integrations::Application.find_by(name: 'msteams')
    ms_teams_app.options.delete(:after_destroy)
    ms_teams_app.save
  end
end
