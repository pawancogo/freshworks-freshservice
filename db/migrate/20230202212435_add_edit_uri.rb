class AddEditUri < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    google_calendar = Integrations::Application.find_by(name: 'google_calendar')
    google_calendar[:options][:edit_url] = '/integrations/google_calendar/edit'
    google_calendar.save
  end

  def self.down
    google_calendar = Integrations::Application.find_by(name: 'google_calendar')
    google_calendar[:options].delete(:edit_url)
    google_calendar.save
  end
end