class Itil::Integrations::DocusignHandler < Struct.new(:params,:current_account,:installed_app)

	include Itil::RedisKeys
  	include Redis::AlertRedis
  	include Integrations::Constants

  	STATUS_ACTION = {"Completed" => 'load_and_update_contract' ,"Declined" => 'reject_contract'}

	def notify
		begin
			activities_hash = []
			env_status = params["DocuSignEnvelopeInformation"]["EnvelopeStatus"]
			recipients = env_status["RecipientStatuses"]["RecipientStatus"]
			remote_id = env_status["EnvelopeID"]
			resource_data = installed_app.integrated_resources.find_by(remote_integratable_id: remote_id)
			configs = resource_data.config_data
			@contract_current = current_account.renewals.find_by(id: resource_data.local_integratable_id)
			recipients = recipients.is_a?(Array) ?  recipients : [recipients]
			recipients.each do |recipient|
				next unless [Contract::ContractConstants::DOCUSIGN_STATUS[:completed],Contract::ContractConstants::DOCUSIGN_STATUS[:declined]].include?(recipient["Status"])
				@comment_info = {:reason => recipient["DeclineReason"] || "Reason not available", :decliner_name => recipient["UserName"] || "Decliner Unknown" } if recipient["Status"].eql?(Contract::ContractConstants::DOCUSIGN_STATUS[:declined])
				matched_signer = configs[:recipients].detect{|rec| rec[recipient["Email"].to_sym] }
				next if (!matched_signer || matched_signer[recipient["Email"].to_sym][:status].eql?(recipient["Status"]))
				matched_signer[recipient["Email"].to_sym][:status] = recipient["Status"]
				activities_hash.push({:name => recipient["UserName"],:status => recipient["Status"]}) 
			end
			configs[:envelope_status] = env_status[:Status]
			resource_data.save! && generate_activity(activities_hash)
			
			if env_status[:Status].eql?(Contract::ContractConstants::DOCUSIGN_STATUS[:completed]) 
				load_and_update_contract(resource_data)
			elsif  env_status[:Status].eql?(Contract::ContractConstants::DOCUSIGN_STATUS[:declined])
				reject_contract
			end
		rescue => e
			Rails.logger.info "Error  :::::::::::::: #{e}"
			NewRelic::Agent.notice_error(e, {:response_data => params})
		end
	end

	private

	def load_and_update_contract resource_data
		sidekiq_hash = {  
			:envelope_id =>  params["DocuSignEnvelopeInformation"]["EnvelopeStatus"]["EnvelopeID"] ,
			:byte_array => params["DocuSignEnvelopeInformation"]["DocumentPDFs"]["DocumentPDF"], 
			:account_id => current_account.id, 
			:contract_renewal_id =>resource_data.local_integratable_id, 
			:doc_ids => resource_data.config_data[:attachments]
		}
		SidekiqWorker.enqueue(Integrations::DocusignFileGenerator, sidekiq_hash)
		current_status = (@contract_current.end_date < Time.zone.now) ? Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired] : (@contract_current.start_date <= Time.zone.now ? Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active] : Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:esigned] )
		@contract_current.process_approval(current_status)
	end

	def reject_contract
		@contract_current.esign_reject @comment_info
	end

	def generate_activity activities_hash
		activities_hash.each do |activity|
		@contract_current.contract.activities.create({
				  :description => 'itil.activities.contract.status_esign.long',
			      :short_descr => 'itil.activities.contract.status_esign.short',
			      :account => current_account,
			      :activity_data => { 'name' => "#{activity[:name].camelize}", 'status' => "#{activity[:status].downcase}" },
			      user: current_account.system_user_from_cache
			    })
		end
	end
end

#recipient signed hash - check for status and update in integrated resource
#{"DocuSignEnvelopeInformation"=>{"xmlns:xsd"=>"http://www.w3.org/2001/XMLSchema", "xmlns:xsi"=>"http://www.w3.org/2001/XMLSchema-instance", "xmlns"=>"http://www.docusign.net/API/3.0", "EnvelopeStatus"=>{"RecipientStatuses"=>{"RecipientStatus"=>[{"Type"=>"Signer", "Email"=>"karthickbabuos@hotmail.com", "UserName"=>"karthick", "RoutingOrder"=>"1", "Sent"=>"2016-03-10T05:38:20.66", "Delivered"=>"2016-03-10T05:38:54.37", "Signed"=>"2016-03-10T05:39:13.773", "DeclineReason"=>{"xsi:nil"=>"true"}, "Status"=>"Completed", "RecipientIPAddress"=>"115.112.69.51", "CustomFields"=>nil, "TabStatuses"=>{"TabStatus"=>{"TabType"=>"SignHere", "Status"=>"Signed", "XPosition"=>"943", "YPosition"=>"1327", "TabLabel"=>"Signature 1", "TabName"=>"Signature", "TabValue"=>nil, "DocumentID"=>"1", "PageNumber"=>"1"}}, "AccountStatus"=>"Active", "RecipientId"=>"c487ec49-f8d9-47a3-bf4f-c3385e6a2365"}, {"Type"=>"Signer", "Email"=>"karthickbabu@freshdesk.com", "UserName"=>"karthick", "RoutingOrder"=>"2", "Sent"=>"2016-03-10T05:39:14.773", "DeclineReason"=>{"xsi:nil"=>"true"}, "Status"=>"Sent", "RecipientIPAddress"=>nil, "CustomFields"=>nil, "TabStatuses"=>{"TabStatus"=>{"TabType"=>"SignHere", "Status"=>"Active", "XPosition"=>"185", "YPosition"=>"1337", "TabLabel"=>"Signature 2", "TabName"=>"Signature", "TabValue"=>nil, "DocumentID"=>"1", "PageNumber"=>"1"}}, "AccountStatus"=>"Active", "RecipientId"=>"e15ae988-59a7-4e5e-9ac0-39cd78b065f2"}]}, "TimeGenerated"=>"2016-03-10T05:39:35.1107726", "EnvelopeID"=>"409cad99-c0b6-4476-9e67-c8134e5f2c29", "Subject"=>"E-sign Freshservice Contract docs", "UserName"=>"karthick babu", "Email"=>"karthickbabu@freshdesk.com", "Status"=>"Sent", "Created"=>"2016-03-10T05:37:47.403", "Sent"=>"2016-03-10T05:39:14.82", "ACStatus"=>"Original", "ACStatusDate"=>"2016-03-10T05:37:47.403", "ACHolder"=>"karthick babu", "ACHolderEmail"=>"karthickbabu@freshdesk.com", "ACHolderLocation"=>"DocuSign", "SigningLocation"=>"Online", "SenderIPAddress"=>"115.112.69.51  ", "EnvelopePDFHash"=>nil, "CustomFields"=>{"CustomField"=>[{"Name"=>"AccountId", "Show"=>"false", "Required"=>"false", "Value"=>"1449183", "CustomFieldType"=>"Text"}, {"Name"=>"AccountName", "Show"=>"false", "Required"=>"false", "Value"=>"Karthick", "CustomFieldType"=>"Text"}, {"Name"=>"AccountSite", "Show"=>"false", "Required"=>"false", "Value"=>"demo", "CustomFieldType"=>"Text"}]}, "AutoNavigation"=>"true", "EnvelopeIdStamping"=>"true", "AuthoritativeCopy"=>"false", "DocumentStatuses"=>{"DocumentStatus"=>{"ID"=>"1", "Name"=>"invoice_1481511987.pdf", "TemplateName"=>nil, "Sequence"=>"1"}}}}, "controller"=>"integrations/adapter", "action"=>"docusign"}
