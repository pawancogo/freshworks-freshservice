class Itil::Integrations::DocusignUtil

	attr_reader :client, :installed_app, :account
	include Integrations::Constants

	SIGNER_INFO_HASH = {:embedded=> false, :name=> "name", :email=> "email", :routing_order=> "order"}

	RESOURCE_CONFIGS_HASH = {:name => 'name', :email=> 'email', :order => 'order', :action => 'action', :status => 'Created'}

	def initialize(options = {})
		@account = Account.current || options[:account]
		@installed_app = account.installed_app_data(APP_NAMES[:docusign]) 
		return if installed_app.blank?
		client_auth_info = {
			:username => installed_app.configs_username,
			:password => installed_app.configsdecrypt_password,
			:integrator_key => installed_app.configs_integrator_key
		}
		@client = DocusignRest::Client.new(client_auth_info)
		@acct = @client.get_account_id
		if @acct[:error]
			@error = @acct[:error] 
		else
			@client.acct_id = @acct[:account_id]
			@base_url = @acct[:base_url]
			@contract = options[:contract]
		end
	end

	def init_esign options={}
		return {errorCode: "I18n.t('cmdb.contract.contract_activated.no_recipient')"} if options[:recipients].blank? 
		@recipients = options[:recipients]
		parsed_response = build_obj_for_envelope(options[:subject],options[:documents],options[:notes] || "Please Find the contract attachments".freeze,)
		return {errorCode: "#{parsed_response['errorCode']}"} unless parsed_response["errorCode"].nil?
		url = generate_signining_tab_url(parsed_response['envelopeId'], options[:return_url])
		remote_data = {:integrated_resource => 
			{
				:remote_integratable_id => parsed_response['envelopeId'], 
				:installed_application_id => installed_app.id, 
				:account => account, 
				:local_integratable_id => @contract.id, 
				:local_integratable_type => Cmdb::ContractRenewal.name,
				:config_data => build_config_data(options[:attachments],@contract)
			},
		'application_id' => @installed_app.application.id}
		Integrations::IntegratedResource.createResource(remote_data) and return url
	end

	def void_esign void_reason
		if load_resource_data
			@client.void_envelope({:envelope_id => @resource.remote_integratable_id, :voided_reason => "#{void_reason}", :base_url => @base_url })
			if @contract.renewal_type.nil?
				status = get_next_status_of_the_contract
				@contract.disable_email = true
				@contract.update_attribute('status',status) && generate_activity("custom_status#{status}")
			else
				generate_activity("custom_status3".freeze)
				@contract.process_approval(nil,true)
			end
			@resource.destroy
		end
	end

	def edit_envelope return_url
		load_resource_data && generate_signining_tab_url(@resource.remote_integratable_id, return_url)
	end

	private

	def generate_signining_tab_url envelope_id, return_url
		@client.post_sender_view({:envelope_id => envelope_id, :return_url => return_url, :base_url=> @base_url})
	end

	def build_config_data attachments, renewal
		{:attachments => attachments, :envelope_status => 'sent', :renewal_status => renewal.status, :recipients => construct_recipient_hash}
	end

	def build_obj_for_envelope subject, docs, notes
		signer_info = process_and_build_signers
		options = {
			:email=>{
				:subject=> "Please sign #{subject}", 
				:body=> notes }, 
				:status=>"created".freeze,
				:signers=> signer_info[:signer],
				:carbon_copies => signer_info[:receiver],
				:documents=> docs,
				:notification => {
					:url => "#{account.url_protocol}://#{account.host}/integrations/adapter/docusign?auth_key=#{@installed_app.generate_jwt_token}"
				},
			:base_url => @base_url
		}
		@client.create_envelope_from_remote_url(options)
	end

  def get_next_status_of_the_contract
    case
    when @contract.end_date&.<(Time.zone.now)
      Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired]
    when @contract.start_date&.<=(Time.zone.now)
      Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
    when @resource.config_data[:renewal_status] == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft] && @contract.approver
      @contract.start_date.present? ? Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved] : Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
    else
      @resource.config_data[:renewal_status]
    end
  end

	def process_and_build_signers
		d_array = {:signer => [], :receiver => []}
		@recipients.each do |signer|
			index = signer.keys.first.split("_").last
			d_array[signer["action_#{index}"].to_sym] << Hash[SIGNER_INFO_HASH.map{ |k,v| [k, (k == :embedded ? v : signer["#{v}_#{index}"])]}]
		end
		d_array
	end

	def parse_and_build_recipients
		d_array = []
		@recipients.each do |signer| 
			index = signer.keys.first.split("_").last
			d_array << Hash[RESOURCE_CONFIGS_HASH.map{ |k,v| [k,(k == :status ? v : signer["#{v}_#{index}"])]}] 
		end
		d_array
	end

	def construct_recipient_hash
		r_users = parse_and_build_recipients
		rec_hash = []
		r_users.each_with_index do |rec,index|
			val = rec.delete(:email)
			rec_hash << {val.to_sym => rec}
		end
		rec_hash.sort!{|r1,r2| r1[r1.keys.first.to_sym][:order].casecmp r2[r2.keys.first.to_sym][:order] }
	end

	def load_resource_data
		@resource = @installed_app.integrated_resources.find_by(local_integratable_id: @contract.id, local_integratable_type: 'Cmdb::ContractRenewal')
	end

	def generate_activity status
		@contract.contract.activities.create({
				  :description => "itil.activities.contract.custom_status.#{status}.long",
			      :short_descr => "itil.activities.contract.custom_status.#{status}.short",
			      :account => @account,
			      :activity_data => {},
			      :user => User.current
			    })
	end

end

#Recipient status
#{"Type"=>"Signer", "Email"=>"karthickbabuos@hotmail.com", "UserName"=>"kasdlkf", "RoutingOrder"=>"1", "Sent"=>"2016-03-10T03:26:32.2", "Delivered"=>"2016-03-10T03:27:45.693", "Signed"=>"2016-03-10T03:28:22.197", "DeclineReason"=>{"xsi:nil"=>"true"}, "Status"=>"Completed", "RecipientIPAddress"=>"115.112.69.51", "CustomFields"=>nil, "TabStatuses"=>{"TabStatus"=>{"TabType"=>"SignHere", "Status"=>"Signed", "XPosition"=>"1062", "YPosition"=>"1275", "TabLabel"=>"Signature 1", "TabName"=>"Signature", "TabValue"=>nil, "DocumentID"=>"1", "PageNumber"=>"1"}}, "AccountStatus"=>"Active", "RecipientId"=>"a5cafe33-c484-42d1-96a8-544c2e0cad7f"}
#params["DocuSignEnvelopeInformation"]["EnvelopeStatus"]["RecipientStatuses"]["RecipientStatus"][0]



