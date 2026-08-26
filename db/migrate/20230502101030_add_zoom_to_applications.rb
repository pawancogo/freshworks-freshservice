# frozen_string_literal: true

class AddZoomToApplications < ActiveRecord::Migration[5.2]
  shard :all

  def self.up 
    application = Integrations::Application.find_or_initialize_by(name: 'zoom')
    application.update(
      name: 'zoom',
      display_name: 'integrations.servicebot.zoom.label',
      description: 'integrations.servicebot.zoom.description',
      options: { direct_install: true,
                 auth_url: '/integrations/zoom/oauth',
                 edit_url: '/integrations/zoom/edit' },
      application_type: 'hidden'
    )
  end

  def self.down
    Integrations::Application.find_by(name: 'zoom').delete
  end
end
