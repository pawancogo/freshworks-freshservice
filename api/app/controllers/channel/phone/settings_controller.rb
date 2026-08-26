class Channel::Phone::SettingsController < ApiApplicationController
	rescue_from Freshcaller::Error, with: :request_error

	include Freshcaller::Auth
	include	Phone::ApiHelper
 	include DefaultLocaleConcern

	before_action :load_object, except: PhoneConstants::INTEGRATION_ACTIONS
	before_action :validate_params

 	def link_account
			fc_acc_resource = build_link_params
			fc_acc_resource.link
			save_fc_account(fc_acc_resource)
			head 204
 	end

 	def signup_account
 			fc_acc_resource = build_signup_params
 			fc_acc_resource.save
			save_fc_account(fc_acc_resource)
			head 204
	end

	def redirect_to_fc
		render_data({ freshcaller_account: { account_url: fc_account_url } })
	end
	
	def ticket_call_assoc
		freshcaller_add_resource(params[:associate][:fc_call_id], params[:associate][:tkt_display_id])
		ir = freshcaller_app.integrated_resources.where(remote_integratable_id: params[:associate][:fc_call_id].to_i).first 
		if ir.nil?
			ir = @item.integrated_resources.create(
				:remote_integratable_id => params[:associate][:fc_call_id],
				:local_integratable_id => params[:associate][:tkt_id],
				:local_integratable_type => "Helpdesk::Ticket"
			)
		else
			ir.local_integratable_id = params[:associate][:tkt_id].to_i
			ir.local_integratable_type = "Helpdesk::Ticket"
			ir.save
		end
		head 204
	end

	def play_recording
		call_id = params[:recording][:fc_call_id].to_i
		render_data({ recording: { url: get_recording(call_id) } })
	end

	def get_fc_account
		render_data(get_fc_account_response)
	end

	# params = {:user_id =>, :email => , :name =>}
	def add_member
		fc_usr_resource = create_user_api
		fc_user = build_fc_user(params[:user_id], fc_usr_resource.id)
		fc_user.save
		response_data = { id: fc_user.user_id, value: fc_user.user.name, email: fc_user.user.email }.tap do |hsh|
			if fc_user.user.avatar.present? || current_account.freshid_org_v2_enabled?
				hsh[:image] = current_account.freshid_org_v2_enabled? ? fc_user.user.avatar_url_with_expiry(:thumb, 1.day.to_i) : fc_user.user.avatar.attachment_url_for_api(:thumb)
			end
		end
		render_data(response_data)
	end

	def remove_member
		@item.user_credentials.find_by(user_id: params[:user_id]).destroy
		head 204
	end

	private
   	
	def validate_params
		action = params[:action].to_sym
		params[:setting].permit(:domain, :email, :password) if action.eql?(:link_account)
		params[:item] = @item if action.eql?(:add_member) || action.eql?(:remove_member)
		params[:associate].permit(:fc_call_id, :tkt_id, :tkt_display_id) if action.eql?(:ticket_call_assoc)
		params[:recording].permit(:fc_call_id) if action.eql?(:play_recording)
	  	fc_validation = Phone::SettingValidation.new(params)
	  	render_errors(fc_validation.errors, fc_validation.error_options) and return unless fc_validation.valid?
	end


    def save_fc_account fc_acc
    	fc_app = current_account.installed_applications.build(:application => fc_application, :configs => {:domain_name => fc_acc.full_domain, :account_id => fc_acc.id, :email => fc_acc.current_user.email	 })
    	fc_add_user = params[:email] ? User.find_by(:email => params[:email]) : current_user
    	build_fc_user(fc_add_user.id, fc_acc.current_user.id, fc_app) if fc_add_user.present? && fc_add_user.agent?
    	fc_app.save
    end

    def build_fc_user usr_id, fc_usr_id, fc_app=@item
    	fc_user = fc_app.user_credentials.build
			fc_user.user_id = usr_id
			fc_user.remote_user_id = fc_usr_id
			return fc_user
    end

    def get_fc_account_response
		{
			freshcaller_account: {
				id: @item.id,
				domain_name: @item.configs[:domain_name],
				account_id: @item.configs[:account_id],
				email_id: @item.configs[:email],
				users: @item.user_credentials.includes(user: :avatar).each_with_object([]) do |fc_user, res|
					res << {
						id: fc_user.user.id,
						value: fc_user.user.name,
						email: fc_user.user.email
					}.tap do |hsh|
						if fc_user.user.avatar.present? || current_account.freshid_org_v2_enabled?
							hsh[:image] = current_account.freshid_org_v2_enabled? ? fc_user.user.avatar_url_with_expiry(:thumb, 1.day.to_i) : fc_user.user.avatar.attachment_url_for_api(:thumb)
						end
					end
				end
			}
		}
	end

    def fc_application
     	Integrations::Application.find_by(name: Integrations::Constants::HIDDEN_APPS[:freshcaller])
    end

    def load_object
    	@item = freshcaller_app
    end

    def fc_account_url
    	"https://#{@item.configs[:domain_name]}/sso/freshservice/#{sign_payload(email: current_user.email)}?redirect_path=/admin/rules/"
    end

	def request_error(exception)
      	render_request_error(exception.error_code.present? ? exception.error_code.to_sym : :unknown_error , 403)
    end

  def force_jwt_auth_except_actions
    %w[link_account signup_account get_fc_account redirect_to_fc add_member remove_member ticket_call_assoc play_recording]
  end
end
