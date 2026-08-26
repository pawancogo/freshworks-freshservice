module Itil::MultiportalHelper
	def create_itil_portal (department_id)
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      # Portal#add_default_workspace_mapping (after_save) needs User.current.id for workspace_shared_settings.created_by
      stub_current_user_for_portal_creation
  		test_portal = FactoryBot.build(:itil_portal,
  			name: Faker::Lorem.characters(number: 30),
  			account_id: @account.id,
  			portal_url: "#{Faker::Internet.domain_name}.com",
  			preferences: {},
        department_id: department_id)
  		test_portal.save
  		test_portal.reload
    end
	end

  def stub_current_user_for_portal_creation
    return if User.current.present?
    user_id = @account.users.first&.id || @account.system_user_from_cache&.id
    stub_user = user_id ? User.find(user_id) : double('User', id: 1)
    allow(User).to receive(:current).and_return(stub_user)
  end

  def add_item(portal_id, desc =  "logo")
    test_item = FactoryBot.build(:helpdesk_attachment,
      account_id: @account.id,
      description: desc,
      content_file_name: "#{Faker::Lorem.words(number: 1).join}.png",
      content_content_type: "image/png",
      content_file_size: 1,
      attachable_id: portal_id)
    test_item.save
  end

end