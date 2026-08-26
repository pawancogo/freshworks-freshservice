module PhoneControllerTestHelper

	def freshcaller_application
		Integrations::Application.find_by(name: Integrations::Constants::HIDDEN_APPS[:freshcaller])
	end

    def build_fc_user usr_id, fc_usr_id, fc_app
    	fc_user = fc_app.user_credentials.build
		fc_user.user_id = usr_id
		fc_user.installed_application_id =  fc_app.id
		fc_user.remote_user_id = usr_id
		return fc_user
	end

	def save_installed_app
		fc_appl = @account.installed_applications.build(:application => freshcaller_application, :configs => {:domain_name => Faker::Internet.url, :account_id => @account.id, :email => Faker::Internet.email})
    	fc_appl.save
	end

	def fc_app
		Account.current.installed_applications.first
	end

	def set_fc_authentication
		payload = {}
  		payload['exp'] = Time.now.to_i + 600
  		payload['agent_email'] =  @fc_user.email
  		signing_key = Freshcaller.configuration.verification_keys[0]
  		jwt = JWT.encode(payload, signing_key)
  		auth = "token="<<JWE.encrypt(jwt, signing_key, alg: 'dir')
  		@controller.request.env['HTTP_AUTHORIZATION'] = auth
		@request.headers['Authorization'] = auth
	end

	def create_agent
		@fc_user = add_agent(@account,name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1,
                  agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
	end

	def create_ticket
		@ticket = @account.tickets.build(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],:requester_id => @fc_user.id)
		@ticket.save!
	end
	
	def create_int_res_ticket(call_id: 111111111)
		@int_res = @account.freshcaller_account.integrated_resources.build({ remote_integratable_id: call_id, installed_application_id: freshcaller_application.id, local_integratable_id: @ticket.id, local_integratable_type: 'Helpdesk::Ticket' })
		@int_res.save!
	end

	def create_note
		@note = @ticket.notes.build(user_id: @fc_user.id,private: true,
      			source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'])
		@note.save_note
	end
	def integrated_resource_note
		@int_res =  @account.freshcaller_account.integrated_resources.build({:remote_integratable_id => 111111111 ,
			:installed_application_id => freshcaller_application.id,:local_integratable_id => @note.id, :local_integratable_type => "Helpdesk::Note"})
		@int_res.save!
	end
end