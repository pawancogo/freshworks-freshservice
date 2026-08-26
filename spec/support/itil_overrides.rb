Dir[File.expand_path(File.join(File.dirname(__FILE__),'itil',  '*.rb'))].each {|f| require f}
%w[ad_user_helper.rb cmdb_test_helper.rb discovery_helper.rb product_helper.rb vendor_helper.rb].each { |file| require "#{Rails.root}/components/cmdb/spec/helpers/cmdb/#{file}" }

module ItilOverrides

	def self.included base
		base.class_eval do
			remove_const :USER_ATTRIBS if const_defined?(:USER_ATTRIBS)
			remove_const :SOLUTION_ARTICLE_ATTRIBS if const_defined?(:SOLUTION_ARTICLE_ATTRIBS)
			remove_const :TICKET_ATTRIBS if const_defined?(:TICKET_ATTRIBS)
			remove_const :TICKET_FIELDS_ATTRIBS if const_defined?(:TICKET_FIELDS_ATTRIBS)
			remove_const :TICKET_UPDATE_ATTRIBS if const_defined?(:TICKET_UPDATE_ATTRIBS)
			remove_const :TIME_ENTRY_ATTRIBS if const_defined?(:TIME_ENTRY_ATTRIBS)
			remove_const :CONTACT_ATTRIBS if const_defined?(:CONTACT_ATTRIBS)
			remove_const :AGENT_USER_ATTRIBS if const_defined?(:AGENT_USER_ATTRIBS)
			remove_const :ROLE_ATTRIBS if const_defined?(:ROLE_ATTRIBS)
			contact_attrs = %w(active address created_at deleted description email external_id helpdesk_agent id job_title language mobile name phone time_zone updated_at department_names location_name custom_field time_format vip_user)
			agent_user_attrs = ["active", "address", "created_at", "customer_id", "deleted", "description", "email", "external_id", "helpdesk_agent", "id", "job_title", "language", "mobile", "name", "phone", "time_zone", "updated_at"]
			role_attrs = %w[created_at default_role description id name scopes updated_at role_type api_name created_by updated_by]
			ticket_attrs = %w[cc_email created_at deleted description description_html display_id due_by email_config_id frDueBy fr_escalated group_id id isescalated notes owner_id priority requester_id responder_id source spam status subject ticket_type to_email updated_at status_name requester_status_name priority_name source_name requester_name responder_name to_emails department_name assoc_problem_id assoc_change_id assoc_change_cause_id assoc_asset_id attachments custom_field department_id_value category sub_category item_category tags workspace_id planned_effort planned_end_date planned_start_date]
			ticket_field_attrs = %w(created_at default deleted description editable_in_portal field_options field_type flexifield_def_entry_id id import_id label label_in_portal level name parent_id position prefered_ff_col required required_for_closure required_in_portal updated_at visible_in_portal choices nested_ticket_fields workspace_id state api_name created_by updated_by)
			time_entry_attrs = %w(billable created_at executed_at id note start_time timer_running updated_at user_id ticket_id agent_name timespent agent_email custom_field it_task_id)
			ticket_update_attrs = %w[deleted display_id subject status_name requester_status_name priority_name source_name requester_name responder_name to_emails department_name assoc_problem_id assoc_change_id assoc_change_cause_id assoc_asset_id description description_html planned_effort planned_end_date planned_start_date]
			user_attr = %w(active address created_at deleted description email external_id helpdesk_agent id job_title language mobile name phone time_zone updated_at last_active time_format custom_field vip_user)
			dept_attr = %w[created_at description domain_names head_id id name prime_user_id updated_at head_name prime_user_name custom_field api_name created_by updated_by workspace_id]
			solution_art_attr = %w(art_type created_at desc_un_html description folder_id hits id modified_at modified_by position status thumbs_down thumbs_up title updated_at user_id tags folder approval_status inserted_into_tickets attachments cloud_files language parent_id outdated workspace_id source deleted template_id)
			project_attrs = ["id", "title", "description", "description_html", "status", "priority", "user_id", "owner_id", "display_id", "deleted", "start_date", "end_date", "closed_at", "created_at", "updated_at", "status_name", "priority_name", "member_ids", "attachments", "percent_completion", "tasks_count", "human_display_id", "total_time_spent", "owner_name"]
			const_set("CONTACT_ATTRIBS", contact_attrs)
			const_set("AGENT_USER_ATTRIBS", agent_user_attrs)
			const_set("ROLE_ATTRIBS", role_attrs)
			const_set("SOLUTION_ARTICLE_ATTRIBS", solution_art_attr)
			const_set("USER_ATTRIBS", user_attr)
			const_set("DEPARTMENT_ATTRIBS", dept_attr)
			const_set("TICKET_ATTRIBS", ticket_attrs)
			const_set("TICKET_FIELDS_ATTRIBS", ticket_field_attrs)
			const_set("TICKET_UPDATE_ATTRIBS", ticket_update_attrs)
			const_set("TIME_ENTRY_ATTRIBS", time_entry_attrs)
			const_set("PROJECT_ATTRIBS", project_attrs)
		end
	end

	def prep_a_ticket
		@group = @account.groups.create(FactoryBot.attributes_for(:group))
		@requester = @account.users.create(FactoryBot.attributes_for(:user, :email => Faker::Internet.email))
		@test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
		@ticket = @account.tickets.create(FactoryBot.attributes_for(:ticket, :requester_id => @requester.id, :responder_id => @test_agent.id, :group_id => @group.id, :created_at => 4.days.from_now))
		@ticket.due_by = [2.days.ago, 10.minutes.from_now, (8*60 + 10).minutes.from_now, 1.days.from_now].sample #[overdue, due within next 8 hrs, today, tomorrow]
		populate_custom_fields # for now hardcoding
		@ticket.save
	end

	def create_dummy_customer
		@customer = @acc.users.where("helpdesk_agent = 0 and email IS NOT NULL and active = 1 and deleted = 0").limit(1).first
		if @customer.nil?
		@customer = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email, :user_role => SpecConstants::CUSTOM_ROLE)
		@customer.save
		end
		@customer
	end

	def create_new_account(domain = "localhost", user_email = Helpdesk::EMAIL[:sample_email], options={})
		reset_itil_seed_key
		allow_any_instance_of(Post).to receive(:post_to_yammer).and_return(true)
		allow_any_instance_of(Itil::RequesterGroup).to receive(:filter_gp_events).and_return(true)
		allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(true)
		allow_any_instance_of(Account).to receive(:agent_password_policy_from_cache).and_return(nil)
		allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true) if options[:freshid_v2_account]

		signup = Signup.new(
			:account_name => 'Test Account',
			:account_domain => domain,
			:locale => I18n.default_locale,
			:user_name => 'Support',
			:user_password => 'test12345',
			:user_password_confirmation => 'test12345',
			:user_email => user_email,
			user_helpdesk_agent: true,
			user_api_key_enabled: true,
            ws_signup_params: {}
		)
		if options[:freshid_v2_account]
			signup.account.freshid_version = "V2"
		end
	    signup.save
		PopulateGlobalBlacklistIpsTable.create_default_record
		@acc = signup.account
		@acc.make_current
		create_dummy_customer
		puts "end create_new_account"
	    @acc
	end

	def create_sla_policy(new_agent)
		dept = FactoryBot.build(:itil_department)
		dept.save
		sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id,
			datatype: { ticket_type: "text"}, conditions: { "group_id" =>["1"], "department_id" =>["#{dept.id}"],"requested_parent_catalog_item" => { ids: ["12","13"]} },
			escalations: { response:  {"1"=>{ time: "1800",  agents_id: ["#{@agent.id}"]}},
            	:resolution=>{"1"=>{:time=>"3600", :agents_id=>["#{new_agent.id}"]}}
            })
		sla_policy.save(validate: false)
        details = {"4"=>{ level: "urgent"},"3"=>{ level: "high"}, "2"=>{ level: "medium"}, "1"=>{ level: "low"}}
        details.each_pair do |k,v|
			sla_details = FactoryBot.build(:sla_details, name: "SLA for #{v[:level]} priority", priority: "#{k}", response_time: "900",
										resolution_time: "900", account_id: @account.id,  override_bhrs: "false",
										escalation_enabled: "1", sla_policy_id: sla_policy.id)
			sla_details.save(validate: false)
		end
        sla_policy
	end

    def create_new_sla_policy(new_agent,group)
		dept = FactoryBot.build(:itil_department)
		dept.save
		sla_policy = FactoryBot.build(:sla_policies, :name => Faker::Lorem.characters(number: 30), :description => Faker::Lorem.paragraph, :account_id => @account.id,
		:datatype => {:ticket_type => "text"},:conditions =>{ "group_id" =>["1"], "department_id" =>["#{dept.id}"],"requested_parent_catalog_item" => {:ids => ["12","13"]} },
		:escalations =>{:response =>{"1"=>{:time =>"1800", agents_id: ["#{@agent.id}"], ag_list: ["#{@group.id}"]}},
			:resolution=>{"1"=>{:time=>"3600",  agents_id: ["#{@agent.id}"], ag_list: ["#{@group.id}"]}}
            })
		sla_policy.save(validate: false)
        details = {"4"=>{:level=>"urgent"},"3"=>{:level=>"high"}, "2"=>{:level=>"medium"}, "1"=>{:level=>"low"}}
        details.each_pair do |k,v|
			sla_details = FactoryBot.build(:sla_details, :name=>"SLA for #{v[:level]} priority", :priority=>"#{k}", :response_time=>"900",
										:resolution_time=>"900", :account_id => @account.id, :override_bhrs=>"false",
										:escalation_enabled=>"1", :sla_policy_id => sla_policy.id)
			sla_details.save(validate: false)
		end
		sla_policy.reload
	end

	private

	def reset_itil_seed_key
		$redis_others.set("SEED_DATA_THROUGH_DJ","false")
	end
end
APIHelper.send :include, ItilOverrides
