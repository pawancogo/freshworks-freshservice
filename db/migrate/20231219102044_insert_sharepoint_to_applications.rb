class InsertSharepointToApplications < ActiveRecord::Migration[5.2]
  shard :all
  def self.up
    application = Integrations::Application.new(
      name: 'sharepoint',
      display_name: 'integrations.sharepoint.label',
      description: 'integrations.sharepoint.description',
      listing_order: '54',
      options: {
        direct_install: true,
        auth_url: '/api/_/sharepoint/oauth',
        edit_url: '/a/federated/sharepoint/edit'
      },
      application_type: 'sharepoint',
      account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID
    )
    application.save
  end

  def self.down
    application = Integrations::Application.find_by(name: 'sharepoint')
    application.destroy if application
  end
end
