class Itil::GoogleUserGettingStartedController < Itil::GoogleUsersImportController

	def index
		fetch_user_emails
	end

	def import_users 
		SidekiqWorker.enqueue(Import::ImportGoogleUsers, {:account_id => current_account.id, 
                            :params => params[:user], :email => current_user.email })
		current_account.create_requester_import({:status => 1})
		flash[:notice] = t('google_import.started')
		redirect_to helpdesk_formatted_dashboard_path
	end

	protected
		def choose_layout 
			SIGNUP_GOOGLE_LAYOUT
		end
end
