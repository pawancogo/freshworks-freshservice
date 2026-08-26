# frozen_string_literal: true

module UsersHelper
  def add_test_agent(account = nil, options = {})
    account = account || @account
    Workspace.primary_workspace.make_current if Workspace.current.blank?
    role_id = options[:role].nil? ? account.roles.account_admin_role.id : options[:role]
    options[:workspace_info] = [
      { workspace_id: Workspace.current.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: role_id }] }
    ] if options[:workspace_info].blank?
    add_agent(account, {name: options[:test_name] || Faker::Lorem.words(number: 2).join(' '),
                        email: options[:test_email] || unique_test_email,
                        active: 1,
                        agent: 1,
                        ticket_permission: 1,
                        role_ids: [role_id],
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
                        license_type: options[:license_type] || Agent.license_types['it_agent'],
                        agent_type: options[:agent_type] || Agent::SUPPORT_AGENT_TYPE,
                        custom_fields: options[:custom_fields],
                        language: options[:language],
                        location_id: options[:location_id]
    })
  end

  def add_test_esm_agent(account = nil, options = {})
    account = account || @account
    role_id = options[:role].nil? ? account.roles.account_admin_role.id : options[:role]
    add_agent(account, {name: Faker::Lorem.words(number: 2).join(' '),
                        email: unique_test_email,
                        active: 1,
                        agent: 1,
                        ticket_permission: 1,
                        role_ids: [role_id],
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
                        license_type: options[:license_type] || Agent.license_types['it_agent'],
                        custom_fields: options[:custom_fields]
    })
  end

  def add_agent(account, options = {})
    unless options[:user_roles_attributes]
      user_roles_attributes = []
      role_ids = options[:role_ids] || Array.wrap(options[:role])
      role_ids.each do |role_id|
        user_roles_attributes << { role_id: role_id, scope: options[:scope] || User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"], group_id: nil }
      end
    else
      options[:user_roles_attributes].each do |role|
        if role.key?(:assignment_scope)
          role[:scope] = User::SCOPE_MAPPING_BY_TOKEN[role[:assignment_scope]]
          if(role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g])
            role[:scope] = User::SCOPE_MAPPING_BY_TOKEN['specified_groups']
            role[:group_id] = options[:group_id]
          end
          role.delete(:assignment_scope)
        end
      end
    end
    new_agent = FactoryBot.build(:agent, :account => account,
                                  :available => 1,
                                  occasional: options[:occasional] || false,
                                  license_type: options[:license_type] || Agent.license_types['it_agent'],
                                  agent_type: options[:agent_type] || Agent::SUPPORT_AGENT_TYPE,
                                  :ticket_permission => options[:ticket_permission])
    new_user = FactoryBot.build(:user, account: account,
                                 name: options[:name] || Faker::Name.name,
                                 email: options[:email] || unique_test_email,
                                 helpdesk_agent: options[:agent] || true,
                                 time_zone: options[:time_zone] || 'Chennai',
                                 user_role: options[:role],
                                 delta: 1,
                                 language: options[:language] || 'en',
                                 user_roles_attributes: options[:user_roles_attributes] || user_roles_attributes,
                                 department_users_attributes: options[:department_users_attributes] || {department_id: []},
                                 location_id: options[:location_id] || nil,
                                 external_id: options[:external_id],
                                 department_head: options[:department_head] || false,
                                 deleted: options[:deleted] || 0,
                                 vip_user: options[:vip_user] || false,
                                 api_key_enabled: options.fetch(:api_key_enabled, true),
                                 skip_user_activation_email: true,
    )
    new_user.agent = new_agent
    observer_of = options[:observer_of] || []
    member_of = options[:member_of] || Array.wrap(options[:group_id])
    group_ids = member_of + observer_of
    new_user.custom_field = options[:custom_fields] if options[:custom_fields].present?
    # User.current is set to nil as sometimes User.current isn't authorized to grant 
    # Account Admin to a new agent. Can remove this once state isn't shared between specs
    if unauthorized_role_grant?(new_user)
      previous_current_user = User.current
      Rails.logger.info "Resetting Current User => Previous Current User: #{previous_current_user&.email}"
      User.reset_current
    end
    new_user.save!
    User.current = User.current || previous_current_user
    if group_ids.present?
      group_ids.each do |group_id|
        role_ids = new_user.user_roles_with_scope.select{|user_role| user_role[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"] && user_role[:group_id].include?(group_id)}.map{|h| h[:role_id]}
        roles = Role.where(id: role_ids)
        ag_grp = AgentGroup.find_or_initialize_by(user_id: new_agent.user_id, account_id: account.id, group_id: group_id) do |ag_group|
          ag_group.observer = observer_of.include?(group_id)
          ag_group.privileges = union_privileges(roles)
          ag_group.leader = !!(account.secret_groups_enabled? && options[:leader_list]&.include?(group_id))
        end
        ag_grp.save!
      end
    end
    Workspace.primary_workspace.make_current if Workspace.current.blank?
    role_id = options[:role].nil? ? account.roles.account_admin_role.id : options[:role]
    options[:workspace_info] = [
      { workspace_id: Workspace.current.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: role_id }] }
    ] if options[:workspace_info].blank?
    if options[:workspace_info].present?
      options[:workspace_info].each do |workspace_info|
        workspace_id = workspace_info[:workspace_id]
        ws_observer_of = workspace_info[:observer_of]
        ws_member_of = workspace_info[:member_of]
        ws_roles = workspace_info[:roles].to_a
        ws_privilege_attributes = { user_id: new_user.id, workspace_id: workspace_id }
        ws_privilege_attributes[:leader] = true if options[:ws_leader_of]&.include?(workspace_id)
        new_user.workspace_privileges.new(ws_privilege_attributes).save
        ws_roles.each do |role_hash|
          role_hash[:workspace_id] = workspace_id
          role_hash.delete(:role_type)
          # find existing or create new
          existing_role = new_user.user_roles.find_by(role_hash)
          existing_role || RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: new_user}).call
        end
        ws_groups = ws_observer_of.to_a + ws_member_of.to_a
        if ws_groups.present?
          ws_groups.each do |group_id|
            role_ids = new_user.user_roles_with_scope.select { |user_role| user_role[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"] && user_role[:group_id].include?(group_id) }.map { |h| h[:role_id] }
            roles = Role.where(id: role_ids)
            ag_grp = AgentGroup.find_or_initialize_by(user_id: new_agent.user_id, workspace_id: workspace_id, account_id: account.id, group_id: group_id) do |ag_group|
              ag_group.observer = observer_of.include?(group_id)
              ag_group.privileges = union_privileges(roles)
              ag_group.leader = !!(account.secret_groups_enabled? && options[:leader_list]&.include?(group_id))
            end
            ag_grp.save!
          end
        end
      end
    end
    # need to update workspace privilege bcz roles added without callback
    new_user.workspace_privileges.each do |workspace_privilege|
      workspace_privilege.leader = true if options[:ws_leader_of]&.include?(workspace_privilege.workspace_id)
      workspace_privilege.save
    end
    new_user.reload
  end

  def unauthorized_role_grant?(new_user)
      User.current &&
      !User.current.privilege?(:manage_account) &&
      new_user.roles_scope.values.flatten.detect { |role| role.privilege?(:manage_account) }
  end

  def union_privileges roles
    return 0 if roles.nil?
    roles.map { |r| r.privileges.to_i }.inject(0, :|)
  end

  def add_agent_with_privilege_scope(privilege, scope)
    role = create_role( { name: Faker::Name.name, privilege_list: privilege, modules_scope: scope})
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id] , scope:  scope[:tickets_scope] )
  end

  def add_new_user(account, options = {})
  
    if options[:email] && !options[:create_new]
      user = User.find_by(email: options[:email])
      return user if user
    end
    new_user = FactoryBot.build(:user, :account => account,
                                 :name => options[:name] || Faker::Name.name,
                                 email: options[:email] || unique_test_email,
                                 :time_zone => "Chennai",
                                 :delta => 1,
                                 :deleted => options[:deleted] || 0,
                                 :blocked => options[:blocked] || 0,
                                 :blocked_at => options[:blocked_at] || nil,
                                 :active => options.fetch(:active, 1),
                                 :customer_id => options[:customer_id] || nil,
                                 privileges_adv: options[:privileges_adv] || {gl: "0", all_g: "0", spec_g: "0", res: "0"},
                                 :user_role => options[:user_role] || nil,
                                 :language => options[:language] || "en",
                                 location_id: options[:location_id] || nil,
                                 job_title: options[:job_title] || nil,
                                 requester_group_ids: options[:requester_group_ids] || [],
                                 department_users_attributes: options[:department_users_attributes] || {department_id: []},
                                 external_id: options[:external_id] || nil,
                                 department_head: options[:department_head] || false,
                                 change_department_head: options[:change_department_head] || false,
                                 phone: options[:phone] || Faker::PhoneNumber.phone_number,
                                 mobile: options[:mobile] || Faker::PhoneNumber.cell_phone,
                                 address: options[:address] || nil,
                                 description: options[:description] || nil,
                                 skip_user_activation_email: true,
                                 ticket_workspace_head: options[:ticket_workspace_head] || false,
                                 freshid_user_id: options[:freshid_user_id] || nil,
                                 helpdesk_agent: options[:helpdesk_agent].nil? ? false : options[:helpdesk_agent],
                                 preferences: options[:preferences] || nil)
    new_user.workspace_users.build(workspace_id: options[:workspace_id]) if options[:workspace_id]
    new_user.skip_freshid = true if new_user.deleted?
    new_user.save!
    new_user.reload
  end

  def add_user_with_multiple_emails(account, number)
    new_user = add_new_user(@account)
    new_user.save
    new_user.reload
    number.times do |i|
      email = "#{Time.now.to_i}#{Faker::Internet.email}"
      new_user.user_emails.build({:email => email})
    end
    new_user.save
    new_user.reload
  end

  def add_user_to_workspace(user, ws_role_info)
    ws_role_info.each do |ws_roles|
      ws_roles[:roles].each do |role|
        role_hash = {
          workspace_id: ws_roles[:workspace].display_id,
          role_id: role[:role_id],
          scope: role[:scope] || User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"],
          group_id: role[:group_id]
        }
        RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
        populate_agent_group_privileges(user, ws_roles[:workspace], role[:role_id], role[:group_id]) if role[:scope] == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]
      end
      ws_p = user.workspace_privileges.find_by(workspace_id: ws_roles[:workspace].display_id) ||
           user.workspace_privileges.new({user_id: user.id, workspace_id: ws_roles[:workspace].display_id})
      ws_p.save
    end
  end

  def populate_agent_group_privileges(user, workspace, spec_group_role_id, group_id)
    spec_group_roles = user.user_roles.where(id: spec_group_role_id)
    return if spec_group_roles.empty?
    group_role_hash = {}
    spec_group_roles.each do |user_role|
      group_role_hash[user_role.group_id] = [] if group_role_hash[user_role.group_id].nil?
      group_role_hash[user_role.group_id] << user_role.role_id
    end

    user.agent.agent_groups.where(group_id: group_id, workspace_id: workspace.display_id).each do |agent_group|
      group_roles = current_account.roles.where(id: group_role_hash[agent_group.group_id])
      agent_group.privileges = user.union_privileges(group_roles).to_s
      agent_group.save
    end
    user.reload
    user.clear_privilege_groups_esm_cache
  end

  def remove_user_role_from_workspace(user, roles, workspace)
    roles.each do |role|
      user.user_roles.where(workspace_id: workspace.display_id, role_id: role.id).destroy_all
    end
    ws_p = user.workspace_privileges.find_by(workspace_id: workspace.display_id) ||
           user.workspace_privileges.new({user_id: user.id, workspace_id: workspace.display_id})
    ws_p.save
  end

  def fake_a_contact
    @params = { :user => {
                  :name => "#{Faker::Name.first_name} #{Faker::Name.last_name}",
                  :email => "#{Time.now.to_i}#{Faker::Internet.email}",
                  :time_zone => "Chennai",
                  :delta => 1,
                  :language => "en"
                }
                }
  end

  def add_new_user_without_email(account, options = {})
    if options[:phone]
      user = User.find_by(phone: options[:phone])
      return user if user
    end
    new_user = FactoryBot.build(:user, :account => account,
                                 :name => options[:name] || Faker::Name.name,
                                 :phone => options[:phone] || Faker::PhoneNumber.phone_number,
                                 :time_zone => "Chennai",
                                 :delta => 1,
                                 :deleted => options[:deleted] || 0,
                                 :user_role => SpecConstants::DEFAULT_USER_ROLE,
                                 :blocked => options[:blocked] || 0,
                                 :customer_id => options[:customer_id] || nil,
                                 :language => "en")
    new_user.save
    new_user.reload
  end

  # Helpers
  def other_user
    u = User.find { |x| @agent.can_assume?(x) } || create_dummy_customer
    u.update_column(:email, "#{Time.now.to_i}#{Faker::Internet.email}")
    u.reload
  end

  def deleted_user
    user = User.find { |x| x.id != @agent.id } || create_dummy_customer
    user.update_column(:deleted, true)
    user.update_column(:email, "#{Time.now.to_i}#{Faker::Internet.email}")
    user.reload
  end

  def forget_user(user)
    user.forgotten = true
    user.save
  end

  def activate_freshid_user(user)
    user.active = user.primary_email.verified = true
    user.save!
  end

  def create_admin_user(account)
   new_user = FactoryBot.build(:admin_user, name: Faker::Lorem.characters(number: 5), email: "#{Faker::Lorem.characters(number: 5)}@freshservice.com", active: true, password: "Freshservice@321", password_confirmation: "Freshservice@321")
   new_user.save!
   new_user
  end

  def create_agent_object(account)
    user_roles_attributes = []
    role_ids = Array.wrap(account.roles.account_admin_role.id)
    role_ids.each do |role_id|
      user_roles_attributes << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil }
    end

    new_agent = FactoryBot.build(:agent, account: account,
                                  available: 1,
                                  occasional: false,
                                  ticket_permission: 1)
    new_user = FactoryBot.build(:user, account: account,
                                 name: Faker::Name.name,
                                 email: "#{Time.now.to_i}#{Faker::Internet.email}",
                                 helpdesk_agent: true,
                                 time_zone: 'Chennai',
                                 active:true,
                                 user_role: SpecConstants::DEFAULT_USER_ROLE,
                                 delta: 1,
                                 language: 'en',
                                 user_roles_attributes: user_roles_attributes,
                                 location_id: nil)
    new_user.agent = new_agent
    new_user
  end

  def make_user_unverified(user = User.current)
    primary_email = user.user_emails.primary.first
    primary_email.verified = false
    primary_email.save
  end

  def make_user_verified(user = User.current)
    primary_email = user.user_emails.primary.first
    primary_email.verified = true
    primary_email.save
  end

  def mask_privileges(privileges)
    masked_privilege = 0
    privileges.each do |privilege|
      next unless PRIVILEGES_BY_NAME.include?(privilege)
      masked_privilege |= 2**PRIVILEGES[privilege]
    end
    masked_privilege
  end

  def unique_test_email
    "user-#{SecureRandom.hex(8)}@example.com"
  end
end
