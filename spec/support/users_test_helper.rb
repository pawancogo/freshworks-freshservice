# frozen_string_literal: true

module UsersTestHelper
  def add_test_agent(account = nil, options = {})
    account = account || @account
    role_id = options[:role].nil? ? account.roles.account_admin_role.id : options[:role]
    add_agent(account, {:name => Faker::Name.name,
                        :email => options[:email] || Faker::Internet.email,
                        :active => 1,
                        :agent => 1,
                        :ticket_permission => 1,
                        :role_ids => [role_id],
                        :user_roles_attributes => options[:user_roles_attributes],
                        department_users_attributes: options[:department_users_attributes],
                        :group_id => options[:group_id],
                        :member_of => options[:member_of],
                        :observer_of => options[:observer_of], 
                        occasional: options[:occasional] || false,
                        external_id: options[:external_id],
                        vip_user: options[:vip_user] || false,
                        api_key_enabled: options.fetch(:api_key_enabled, true),
                        deleted: options[:deleted] || false,
                        workspace_info: options[:workspace_info] || nil,
                        license_type: options[:license_type] || Agent.license_types['it_agent']
                        })
  end

  def add_test_esm_agent(account = nil, options = {})
    account = account || @account
    # Need to remove the stubs has_role once esm enabled.
    allow_any_instance_of(User).to receive(:has_role?).and_return(true)
    add_agent(account, {name: Faker::Lorem.words(number: 2).join(' '),
                        email: "#{Time.now.to_i}#{Faker::Internet.email}",
                        active: 1,
                        agent: 1,
                        ticket_permission: 1,
                        user_roles_attributes: options[:user_roles_attributes],
                        department_users_attributes: options[:department_users_attributes],
                        occasional: options[:occasional] || false,
                        external_id: options[:external_id],
                        department_head: options[:department_head] || false,
                        leaders: options[:leaders] || [],
                        deleted: options[:deleted] || 0,
                        vip_user: options[:vip_user] || false,
                        api_key_enabled: options.fetch(:api_key_enabled, true),
                        workspace_info: options[:workspace_info] || nil,
                        license_type: options[:license_type] || Agent.license_types['it_agent']
    })
  ensure
    allow_any_instance_of(User).to receive(:has_role?).and_return(false)
  end

  def add_agent(account, options = {})
    unless options[:user_roles_attributes]
      user_roles_attributes = []
      role_ids = options[:role_ids] || Array.wrap(options[:role])
      role_ids.each do |role_id| 
        user_roles_attributes << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"], group_id: nil }
      end
    end
    new_agent = FactoryBot.build(:agent,
                                  account_id: account.id,
                                  available: 1,
                                  occasional: options[:occasional] || false,
                                  license_type: options[:license_type] || Agent.license_types['it_agent'],
                                  ticket_permission: options[:ticket_permission])
    new_user = FactoryBot.build(:user,
                                 account_id: account.id,
                                 name: options[:name] || Faker::Name.name,
                                 email: options[:email] || Faker::Internet.email,
                                 helpdesk_agent: options[:agent] || 1,
                                 time_zone: options[:time_zone] || "Chennai",
                                 active: options[:active] || 1,
                                 user_role: options[:role],
                                 delta: 1,
                                 language: "en",
                                 deleted: options[:deleted] || false,
                                 user_roles_attributes: options[:user_roles_attributes] || user_roles_attributes,
                                 department_users_attributes: options[:department_users_attributes] || {department_id: []},
                                 external_id: options[:external_id],
                                 vip_user: options[:vip_user] || false,
                                 api_key_enabled: options.fetch(:api_key_enabled, true),
                                 skip_user_activation_email: true)
    allow_any_instance_of(User).to receive(:update_agents_count_in_crm?).and_return(true)
    allow_any_instance_of(User).to receive(:has_role?).and_return(true)
    new_user.agent = new_agent
    observer_of = options[:observer_of] || []
    member_of = options[:member_of] || Array.wrap(options[:group_id])
    group_ids = member_of + observer_of
    new_user.custom_field = options[:custom_fields] if options.key?(:custom_fields)
    new_user.save!
    if group_ids.present?
      group_ids.each do |group_id|
        role_ids = new_user.user_roles_with_scope.select{|user_role| user_role[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"] && user_role[:group_id].include?(group_id)}.map{|h| h[:role_id]}
        roles = Role.where(id: role_ids)
        ag_grp = AgentGroup.new(:user_id => new_agent.user_id , :account_id => account.id, :group_id => group_id, 
                 :observer => observer_of.include?(group_id), :privileges => union_privileges(roles))
        ag_grp.save!
      end
    end
    if options[:workspace_info].present?
      options[:workspace_info].each do |workspace_info|
        workspace_id = workspace_info[:workspace_id]
        ws_observer_of = workspace_info[:observer_of] || []
        ws_member_of = workspace_info[:member_of] || []
        ws_roles = workspace_info[:roles].to_a
        new_user.workspace_privileges.new({user_id: new_user.id, workspace_id: workspace_id}).save
        ws_roles.each do |role_hash|
          role_hash[:workspace_id] = workspace_id
          RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: new_user}).call
        end
        ws_groups = ws_observer_of.to_a + ws_member_of.to_a
        if ws_groups.present?
          ws_groups.each do |group_id|
            role_ids = new_user.user_roles_with_scope.select { |user_role| user_role[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"] && user_role[:group_id].include?(group_id) }.map { |h| h[:role_id] }
            roles = Role.where(id: role_ids)
            ag_grp = AgentGroup.new(user_id: new_agent.user_id , account_id: account.id, group_id: group_id,
                                    observer: observer_of.include?(group_id), privileges: union_privileges(roles),
                                    leader: !!(account.secret_groups_enabled? && options[:leader_list]&.include?(group_id)),
                                    workspace_id: workspace_id)
            ag_grp.save!
          end
        end
      end
    end
    # need to update workspace privilege bcz roles added without callback
    new_user.workspace_privileges.each { |workspace_privilege| workspace_privilege.save }
    allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(false)
    new_user.reload
  ensure
    allow_any_instance_of(User).to receive(:has_role?).and_return(true)
    allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(false)
  end

  def add_new_user(account, options = {})
    if options[:email]
      user = User.find_by(email: options[:email])
      return user if user
    end
    new_user = FactoryBot.build(:user, :account => account,
                                 :name => options[:name] || Faker::Name.name,
                                 :email => options[:email] || "#{Time.now.to_i}#{Faker::Internet.email}",
                                 :time_zone => "Chennai",
                                 :delta => 1,
                                 :deleted => options[:deleted] || 0,
                                 :blocked => options[:blocked] || 0,
                                 :blocked_at => options[:blocked_at] || nil,
                                 :active => options.fetch(:active, 1),
                                 :customer_id => options[:customer_id] || nil,
                                 privileges_adv: options[:privileges_adv] || {gl: '0', all_g: '0', spec_g: '0', res: '0' },
                                 :user_role => options[:user_role] || nil,
                                 :language => options[:language] || "en",
                                 location_id: options[:location_id] || nil,
                                 requester_group_ids: options[:requester_group_ids] || [],
                                 department_users_attributes: options[:department_users_attributes] || {department_id: []},
                                 external_id: options[:external_id],
                                 department_head: options[:department_head] || false,
                                 change_department_head: options[:change_department_head] || false,
                                 skip_user_activation_email: true)
    new_user.custom_field = options[:custom_fields] if options.key?(:custom_fields)
    new_user.workspace_users.build(workspace_id: options[:workspace_id]) if options[:workspace_id]
    new_user.user_emails_attributes = options[:user_emails_attributes] if options[:user_emails_attributes]
    # user_obj saves skip UserCreate#assign_basic_attributes, which sets skip_freshid when deleted.
    new_user.skip_freshid = true if new_user.deleted?
    new_user.save!
    new_user.reload
  end
  
  def union_privileges roles
    return "0" if roles.nil?
    roles.map { |r| r.privileges.to_i }.inject(0, :|)
  end

  def check_forget_without_enqueuing_block_user
    # sidekiq fake/testing
    Sidekiq::Testing.disable! do
      queue = Sidekiq::ScheduledSet.new
      queue.clear

      yield

      # should enqueue only forget_user job
      # shouldn't enqueue block_user
      job_count = queue.scan("BlockUser").select {|job| job.klass == 'BlockUser' }.size
      assert_equal job_count, 0
    end
  end
end
