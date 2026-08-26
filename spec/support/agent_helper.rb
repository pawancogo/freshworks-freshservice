module AgentHelper

  def add_agent_to_account(account, options={})
    available = options[:available] || 1
    options[:email] = options[:email] || Faker::Internet.email
    new_agent = FactoryBot.build(:agent, :signature => "Regards, #{options[:first_name]}",
                                      :account_id => account.id, 
                                      available: available,
                                    scoreboard_level_id: options[:scoreboard_level_id])
    new_user = FactoryBot.build(:user, :account_id => account.id,
                                    :first_name => options[:first_name],
                                    :last_name => options[:last_name],
                                    :email => options[:email],
                                    description: options[:description],
                                    job_title: options[:job_title],
                                    address: options[:address],
                                    phone: options[:phone],
                                    mobile: options[:mobile],
                                    reporting_manager_id: options[:reporting_manager_id],
                                    location_id: options[:location_id],
                                    vip_user: options[:vip_user],
                                    api_key_enabled: options.fetch(:api_key_enabled, true),
                                    time_format: options[:time_format],
                                    time_zone: "Chennai",
                                    single_access_token: Faker::Lorem.characters(number: 20),
                                    :helpdesk_agent => true, 
                                    :active => options[:active], 
                                    :user_role => options[:role], 
                                    :delta => 1, 
                                    language: "en")
    new_user.agent = new_agent
    new_user.user_roles_attributes = options[:user_roles_attributes] || [{role_id: account.roles.second.id , scope: 0, group_id: nil}]
    new_user.save
    new_user.reload
    
    if options[:group_id]
      ag_grp = AgentGroup.new(user_id: new_user.id, account_id: account.id, group_id: options[:group_id])
      ag_grp.save!
    end
    account.users << new_user
    new_agent
  end

  def agent_import_allowed_fields(account)
    agent_import_headers = Import::Users::AgentUtil::AGENT_IMPORT_FIELDS_FOR_ALL.dup
    agent_import_headers.update(Import::Users::AgentUtil::AGENT_IMPORT_OBSERVER_OF) if account.features_included?(:agent_assignability)
    agent_import_headers.update(Import::Users::AgentUtil::AGENT_IMPORT_TIME_ZONE) if account.features_included?(:multi_timezone)
    agent_import_headers.update(Import::Users::AgentUtil::AGENT_IMPORT_TIME_FORMAT)
    agent_import_headers.update(Import::Users::AgentUtil::AGENT_IMPORT_LANGUAGE) if account.features_included?(:multi_language)
    agent_import_headers.update(Import::Users::AgentUtil::AGENT_IMPORT_GAMIFICATION) if account.has_features?([:gamification, :gamification_enable])
    agent_import_headers
  end

  def stub_business_agent_addon_spec(limit_reached = false)
    allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
    allow(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(limit_reached)
  end
end
