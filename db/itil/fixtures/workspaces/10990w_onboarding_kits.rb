account = Account.current
ob_form = account.employee_onboarding_form
workspace_id = Current.workspace_creation_seeding[:workspace_id]
return if ob_form.blank?
c_items = ['ID Card', 'Apple MacBook', 'Zoom'].freeze

if account.onboarding_kits.blank? && workspace_id.to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
	begin
		catalog_items = account.catalog_items.where(name: c_items).pluck(:name, :id).to_h
		kit = account.onboarding_kits.build
		kit.field_data = { name: 'All employees', conditions: { data: [] } }
		kit.item_data = [{"id" => catalog_items['ID Card'], "required": false},
					{"id" => catalog_items['Apple MacBook'], "required": false},
					{"id" => catalog_items['Zoom'], "required": false}]
		kit.actor_id = FormService::EmpOnboardingConstants::INITIATOR
		kit.save!
	rescue => e
		Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Error while saving onboarding_kits, acc: #{Account.current.id}") }
	    NewRelic::Agent.notice_error(e, {description: "Error occurred while setting up Emp Onboarding template for ACC ID = #{account.id}"}) if Rails.env.staging?
	end
end
