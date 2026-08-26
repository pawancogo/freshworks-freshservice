class InsertOneDriveToApplications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    application = Integrations::Application.new(
      name: 'one_drive',
      display_name: 'integrations.one_drive.label',
      description: 'integrations.one_drive.description',
      listing_order: '55',
      options: {
        :keys_order => [:client_id],
        :client_id => {
          :type => :text,
          :required => :true,
          :label => "integrations.one_drive.form.client_id",
          :info=>"integrations.one_drive.form.client_id_info"
        }
      },
      application_type: 'one_drive',
      account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID
    )
    application.save
  end

  def self.down
    application = Integrations::Application.find_by(name: 'one_drive')
    application.destroy if application
  end
end
