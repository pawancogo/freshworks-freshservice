class Integrations::OauthUtilController < ApplicationController
include Integrations::OauthHelper

  before_action { |c| c.check_agent_app_access c.params[:app_name] }

	def get_access_token
			begin
				app_name = params[:app_name]
				
				Rails.logger.debug "Getting new access token from #{app_name}  " + params.inspect
				
				app = Integrations::Application.find_by(name: app_name)
				inst_app = current_account.installed_applications.find_by(application_id: app.id)
				
				## FETCH "REFRESH TOKEN"
					if(app.user_specific_auth?)
						user_credential = inst_app.user_credentials.find_by(user_id: current_user.id)
						refresh_token = user_credential.auth_info['refresh_token']
					else
						refresh_token = inst_app[:configs][:inputs]['refresh_token']
					end
				
				## REFRESH THE "ACCESS TOKEN" USING THE "REFRESH TOKEN"
				
					access_token = get_oauth2_access_token(app.oauth_provider, refresh_token, app_name)
				## STORE THE NEW "ACCESS TOKEN" IN DATABASE.
				# AB11584601185B7v4qC1yXvzK9Q4IRz0IC4lM5obSocco41Gc9
					if(app.user_specific_auth?)
						user_credential.auth_info.merge!({'oauth_token' => access_token.token})
						user_credential.auth_info.merge!({'refresh_token' => access_token.refresh_token}) if app_name == "box"
						user_credential.save
					else
						inst_app[:configs][:inputs]['oauth_token'] = access_token.token
						if app_name == "quickbooks".freeze
							inst_app[:configs][:inputs]['refresh_token'] = access_token.refresh_token
							inst_app[:configs][:inputs]['token_renewal_date'] = access_token.expires_at
							inst_app[:configs][:inputs]['refresh_token_expires_in'] = Time.now.to_i + access_token.params["x_refresh_token_expires_in"].to_i 
						end
						inst_app.save
					end
				
				render :json => {:access_token => access_token.token}
			rescue Exception => e
				Rails.logger.error "Error getting access token from #{app_name}. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
				render :json => {:error=> "#{e}"}
			end
	end

end
