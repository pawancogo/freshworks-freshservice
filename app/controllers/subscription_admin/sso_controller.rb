class SubscriptionAdmin::SsoController < ApplicationController

include AdminControllerMethods

def index	
end

def get_sso
	flash[:sso] = sso_params(params[:account_id], params[:portal_url])
	redirect_to :action => "index"
end

private

	def sso_params(account_id, domain)
		begin
		Sharding.select_shard_of(account_id) do 
			account = Account.fetch_by_id(account_id)
			portal = account.portals.find_by(portal_url: domain) if domain.present?
			unless portal
			 	portal = account.main_portal_from_cache
			 	domain = account.full_domain
			end
			account_admin = account.account_managers.sample
			"#{domain}/login/sso?name=#{account_admin.name}&email=#{account_admin.email}&hash=#{Digest::MD5.hexdigest(account_admin.name+ portal.shared_secret + account_admin.email)}&skip_rr=true" 
		end
		rescue => e
			"Sorry. The account id is not valid"
		end
	end

	def check_admin_user_privilege
		check_user_previlege(:sso)
	end 


end