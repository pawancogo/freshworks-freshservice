module Cmdb::SAMHelper
		
	def add_software_and_installation(sw_name,item_id)
		app = Cmdb::Application.create(name: sw_name, author_type: Cmdb::Application::AUTHOR_TYPE[:asset_discovery])
		app.application_installations.create(config_item_id: item_id)
		app
	end 

end 
