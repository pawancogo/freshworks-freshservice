module Cmdb::AdUserHelper

	def create_ad_user params = {}, build_only = false
		parameters = {}
		parameters[:login_name] = params[:login_name] if params[:login_name]
		parameters[:itil_domain] = params[:itil_domain] if params[:itil_domain]
		build_only ? FactoryBot.build(:itil_ad_user, parameters) : FactoryBot.create(:itil_ad_user, parameters)
	end

end
