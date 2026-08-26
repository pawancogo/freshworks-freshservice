module IntegrationServices::Services
	module OfficeCalendar
		class OfficeCalendarResource < IntegrationServices::GenericResource

			# Reference links: https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-vista/cc749073(v=ws.10)

			MICROSOFT_TIME_ZONE = {"Pacific/Midway" => "Dateline Standard Time", "Pacific/Pago_Pago" => "UTC-11", "Pacific/Honolulu" => "Hawaiian Standard Time", "America/Juneau" => "Alaskan Standard Time", "America/Los_Angeles" => "Pacific Standard Time", "America/Tijuana" => "Pacific Standard Time", "America/Denver" => "Mountain Standard Time", "America/Phoenix" => "US Mountain Standard Time", "America/Chihuahua" => "Mountain Standard Time (Mexico)", "America/Mazatlan" => "Mountain Standard Time (Mexico)",
			"America/Chicago" => "Central Standard Time", "America/Regina" => "Canada Central Standard Time", "America/Mexico_City" => "Mexico Standard Time", "America/Monterrey" => "Central Standard Time (Mexico)", "America/Guatemala" => "Central America Standard Time", "America/New_York" => "Eastern Standard Time", "America/Indiana/Indianapolis" => "US Eastern Standard Time", "America/Bogota" => "SA Pacific Standard Time", "America/Lima" => "SA Pacific Standard Time", 
			"America/Halifax" => "Atlantic Standard Time", "America/Caracas" => "Venezuela Standard Time", "America/La_Paz" => "SA Western Standard Time", "America/Santiago" => "Pacific SA Standard Time", "America/St_Johns" => "Newfoundland Standard Time", "America/Sao_Paulo" => "E. South America Standard Time", "America/Argentina/Buenos_Aires" => "Argentina Standard Time", "America/Guyana" => "SA Western Standard Time", "America/Godthab" => "Greenland Standard Time", 
			"Atlantic/South_Georgia" => "Mid-Atlantic Standard Time", "Atlantic/Azores" => "Azores Standard Time", "Atlantic/Cape_Verde" => "Cape Verde Standard Time", "Europe/Dublin" => "GMT Standard Time", "Europe/Lisbon" => "GMT Standard Time", "Europe/London" => "GMT Standard Time", "Africa/Casablanca" => "Greenwich Standard Time", "Africa/Monrovia" => "Greenwich Standard Time", "Etc/UTC" => "Greenwich Standard Time", "Europe/Belgrade" => "Central Europe Standard Time", 
			"Europe/Bratislava" => "Central Europe Standard Time", "Europe/Budapest" => "Central Europe Standard Time", "Europe/Ljubljana" => "Central Europe Standard Time", "Europe/Prague" => "Central Europe Standard Time", "Europe/Sarajevo" => "Central European Standard Time", "Europe/Skopje" => "Central European Standard Time", "Europe/Warsaw" => "Central European Standard Time", "Europe/Zagreb" => "Central European Standard Time", "Europe/Zurich" => "Central European Standard Time", "Europe/Brussels" => "Romance Standard Time",
			"Europe/Copenhagen" => "Romance Standard Time", "Europe/Madrid" => "Romance Standard Time", "Europe/Paris" => "Romance Standard Time", "Europe/Amsterdam" => "W. Europe Standard Time", "Europe/Berlin" => "W. Europe Standard Time", "Europe/Rome" => "W. Europe Standard Time", "Europe/Stockholm" => "W. Europe Standard Time", "Europe/Vienna" => "W. Europe Standard Time", "Africa/Algiers" => "W. Central Africa Standard Time", "Europe/Bucharest" => "E. Europe Standard Time", 
			"Africa/Cairo" => "Egypt Standard Time", "Europe/Helsinki" => "FLE Standard Time", "Europe/Kiev" => "FLE Standard Time", "Europe/Riga" => "FLE Standard Time", "Europe/Sofia" => "FLE Standard Time", "Europe/Tallinn" => "FLE Standard Time", "Europe/Vilnius" => "FLE Standard Time", "Europe/Athens" => "GTB Standard Time", "Europe/Istanbul" => "GTB Standard Time", "Europe/Minsk" =>"GTB Standard Time", "Asia/Jerusalem" => "Israel Standard Time", "Africa/Harare" => "South Africa Standard Time",
			"Africa/Johannesburg" => "South Africa Standard Time", "Europe/Moscow" => "Russian Standard Time", "Asia/Kuwait" => "Arab Standard Time", "Asia/Riyadh" => "Arab Standard Time", "Africa/Nairobi" => "E. Africa Standard Time", "Asia/Baghdad" => "Arabic Standard Time", "Asia/Tehran" => "Iran Standard Time", "Asia/Muscat" => "Arabian Standard Time", "Asia/Baku" => "Azerbaijan Standard Time", "Asia/Tbilisi" => "Georgian Standard Time", "Asia/Yerevan" => "Caucasus Standard Time", 
			"Asia/Kabul" => "Afghanistan Standard Time", "Asia/Yekaterinburg" => "Ekaterinburg Standard Time", "Asia/Karachi" => "Pakistan Standard Time", "Asia/Tashkent" => "West Asia Standard Time", "Asia/Kolkata" => "India Standard Time", "Asia/Kathmandu" => "Nepal Standard Time", "Asia/Dhaka" => "Central Asia Standard Time", "Asia/Colombo" => "Sri Lanka Standard Time", "Asia/Almaty" => "Omsk Standard Time", "Asia/Novosibirsk" => "N. Central Asia Standard Time", 
			"Asia/Rangoon" => "Myanmar Standard Time", "Asia/Bangkok" => "SE Asia Standard Time", "Asia/Jakarta" => "SE Asia Standard Time", "Asia/Krasnoyarsk" => "North Asia Standard Time", "Asia/Shanghai" => "China Standard Time", "Asia/Chongqing" => "China Standard Time", "Asia/Hong_Kong" => "China Standard Time", "Asia/Urumqi" => "China Standard Time", "Asia/Kuala_Lumpur" => "Singapore Standard Time", "Asia/Singapore" => "Singapore Standard Time", "Asia/Taipei" => "Taipei Standard Time", 
			"Australia/Perth" => "W. Australia Standard Time", "Asia/Irkutsk" => "North Asia East Standard Time", "Asia/Ulaanbaatar" => "North Asia East Standard Time", "Asia/Seoul" => "Korea Standard Time", "Asia/Tokyo" => "Tokyo Standard Time", "Asia/Yakutsk" => "Yakutsk Standard Time", "Australia/Darwin" => "AUS Central Standard Time", "Australia/Adelaide" => "Cen. Australia Standard Time", "Australia/Melbourne" => "AUS Eastern Standard Time", "Australia/Sydney" => "AUS Eastern Standard Time", 
			"Australia/Brisbane" => "E. Australia Standard Time", "Australia/Hobart" => "Tasmania Standard Time", "Asia/Vladivostok" => "Vladivostok Standard Time", "Pacific/Guam" => "West Pacific Standard Time", "Pacific/Port_Moresby" => "West Pacific Standard Time", "Asia/Magadan" => "Central Pacific Standard Time", "Pacific/Noumea" => "Central Pacific Standard Time", "Pacific/Fiji" => "Fiji Standard Time", "Asia/Kamchatka" => "Fiji Standard Time", 
			"Pacific/Majuro" => "Fiji Standard Time", "Pacific/Auckland" => "New Zealand Standard Time", "Pacific/Tongatapu" => "Tonga Standard Time", "Pacific/Fakaofo" => "Tonga Standard Time", "Pacific/Apia" => "Tonga Standard Time",
			"Etc/GMT+12" => "Dateline Standard Time", "America/Puerto_Rico" => "SA Western Standard Time", "Europe/Kaliningrad" => "E. Europe Standard Time", "Europe/Volgograd" => "Russian Standard Time", "Pacific/Guadalcanal" => "Central Pacific Standard Time" }.freeze

		  	def faraday_builder(b)
		        b.headers["Authorization"] = "Bearer #{user_cred.auth_info['oauth_token']}"
		        b.headers["Accept"] = "application/json"
		        b.headers["Content-Type"] = "application/json"
		        b.headers["Prefer"] = 'outlook.timezone= "'+ @prefered_time_zone + '"' if @prefered_time_zone
		        b.use FaradayMiddleware::FollowRedirects, limit: 3
		        b.use FaradayMiddleware::Oauth2Refresh, { :oauth2_access_token => (saved_access_token || get_access_token_object), :limit => 3 }
		    end

				def server_url
					'https://graph.microsoft.com/v1.0/me'
				end

	  	    def user_cred
		      	@user_cred = @user_cred || @service.meta_data[:user_credential]
	        end

			def process_response(response, *success_codes, &block)
			    if success_codes.include?(response.status)
			      if response.env[:new_token]
			        user_cred.auth_info["oauth_token"] = response.env[:new_token]
			        user_cred.auth_info["refresh_token"] = response.env[:new_refresh_token] if response.env[:new_refresh_token]
			        set_access_token(response.env[:new_token])
			        user_cred.save!
			        http_reset
			      end
			      yield parse(response.body)
			    elsif response.status.between?(400, 499)
		          error = parse(response.body)
		          error_msg = error.dig('error', 'message') || I18n.t("integrations.missing_error_message", message: error)
		          raise RemoteError.new("#{error_msg}", response.status.to_s)
		        else
		          raise RemoteError.new("Unhandled error: STATUS=#{response.status} BODY=#{response.body}", response.status.to_s)
		        end
		    end

		    def prefered_time_zone time_zone
		    	@prefered_time_zone = time_zone
		    end
		    
		  private
		   	def get_access_token_object
		   		oauth_options = { :site => 'https://login.microsoftonline.com',
                            :authorize_url => '/common/oauth2/v2.0/authorize',
                            :token_url => '/common/oauth2/v2.0/token'
                        }
	        	oauth_configs = Integrations::OAUTH_CONFIG_HASH["office365"]
	        	oauth_options = oauth_options.symbolize_keys
	        	client = OAuth2::Client.new(oauth_configs["consumer_token"], oauth_configs["consumer_secret"], oauth_options)
	         	token_hash = {
		            :access_token => user_cred.auth_info['oauth_token'],
		            :refresh_token => user_cred.auth_info['refresh_token'],
		            :client_options => oauth_options,
		            :header_format => {}
          		}
          		access_token = OAuth2::AccessToken.from_hash(client, token_hash)
		   	end

		   	def office_token_redis_key
		   		Redis::RedisKeys::INTEGRATIONS_AUTH_TOKEN % {:account_id => user_cred[:account_id], :installed_app_id => user_cred[:installed_application_id], :user_id => user_cred[:user_id]}
		   	end

		   	def saved_access_token
		   		BaseRedis.get_key(office_token_redis_key)
		   	end

		   	def set_access_token token
				BaseRedis.set_key_and_expiry(office_token_redis_key, token, 3300)  # expire token after 55 minutes  
		   	end
		end
	end
end