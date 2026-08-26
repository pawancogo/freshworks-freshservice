class MergeRequesters < BaseWorker

  sidekiq_options queue: :merge_requesters

  BATCH_LIMIT = 500

  VOTE_OPTIONS = {
    :object     => "votes",
    :poly_type  => :voteable_type, 
    :poly_id    => "voteable_id", 
    :types      => ["Solution::Article"],
    :user       => :user_id,
    :class_name => "Vote"
  }

  TAG_OPTIONS = {
    :object     => "tag_uses",
    :poly_type  => :taggable_type,
    :poly_id    => "tag_id",
    :types      => ["User"],
    :user       => :taggable_id,
    :class_name => "Helpdesk::TagUse"
  }

  APPROVALS = {
    :object     => "approvals",
    :poly_type  => :approvable_type,
    :poly_id  => "approvable_id",
    :types      => ["Helpdesk::Ticket", "Itil::Change"],
    :user       => :member_id,
    :class_name => "Itil::Approval" #adding for rails 2. Can be removed on moving to rails 3
  }

  def perform(args)
    begin
      current_transaction_account = Account.current
      parent_user = current_transaction_account.contacts.find_by(id: args[:parent])
      return if parent_user.nil?
      merge_current_account_users(parent_user, args[:children], current_transaction_account)
      merge_org_account_users(args[:child_user_emails], parent_user, current_transaction_account) if current_transaction_account.login_with_alias?
    rescue => e
      NewRelic::Agent.notice_error(e, { description: "Error while merging #{args[:children].join(", ")} with #{args[:parent]} on Account #{current_transaction_account&.id}" })
    end
  end

  private

  def handle_dependencies(parent)
    parent.generate_event_id if parent.event_uuid.nil?
    parent.update_es_index
    parent.safe_send(:push_to_central_v2)
  end

  def merge_current_account_users(parent_user, children_users_id, current_transaction_account)
    children = current_transaction_account.all_users.contacts.where({id: children_users_id, string_uc04: parent_user.id})
    merge_users_data(parent_user, children, current_transaction_account)
  end

  def merge_users_data(parent, children, account)
    return if parent.nil?
    move_child_resources_to_parent(children, parent, account)
    user_attribute = user_attributes(account)
    move_if_exists(user_attribute, children, parent)
    children.each(&:save)
    parent.save_freshid_attributes! if account.freshid_org_v2_enabled?
    handle_dependencies(parent) unless parent.changed? # If no attribute copied from secondary user to primary user, parent_user won't trigger callbacks, need to call it specifically as user_emails table also updated without callbacks via update_all
    parent.save
  end

  def merge_org_account_users(child_user_emails, parent_user, current_transaction_account)
    current_account_id = current_transaction_account.id
    main_account_parent_user = parent_user
    org_accounts = current_transaction_account.organisation.account_ids
    org_accounts.each do |account_id|
      begin
        next if current_account_id == account_id
        Sharding.select_shard_of(account_id) do
          child_account = Account.fetch_by_id(account_id)&.make_current
          merge_child_account_users(child_account, main_account_parent_user.email, child_user_emails)
        end
      rescue => e
        Rails.logger.info "Error while merging users in account >>> #{e&.inspect} >>> #{e&.backtrace} >>> #{e&.message}"
      ensure
        Account.reset_current
      end
    end
    Sharding.select_shard_of(current_account_id) do
      Account.fetch_by_id(current_account_id)&.make_current
      main_account_parent_user.update_freshid_user({ u_emails: main_account_parent_user.user_emails.where(primary_role: false).map(&:email) })
    end
  end

  def merge_child_account_users(child_account, parent_user_email, child_user_emails)
    parent_user = child_account.contacts.find_by(email: parent_user_email)
    child_users = child_account.contacts.where({email: child_user_emails})
    return if parent_user&.deleted? || child_users&.blank?
    change_department_head_and_merge(parent_user, child_users)
    merge_users_data(parent_user, child_users, child_account)
  end

  def change_department_head_and_merge(parent_user, child_users)
    children_depts = []
    child_users.each do |child_user|
      next if child_user.deleted?
      children_depts << child_user.department_users.map(&:department_id)
      parent_user.department_head ||= child_user.department_head # deleting target_user will reset privileges, hence capturing department_head here
      parent_user.change_department_head ||= child_user.change_department_head
      update_child_emails_to_parent(child_user, parent_user)
    end
    parent_user.department_users_attributes = {department_id: children_depts.flatten.uniq.join(","), build_only: true}
    parent_user.save
  end

  def update_child_emails_to_parent(child_user, parent_user)
    begin
      child_user.deleted = true
      child_user.user_emails.update_all({user_id: parent_user.id, primary_role: false, verified: parent_user.active?})
      child_user.email = nil
      child_user.parent_id = parent_user.id
      child_user.save
    rescue => error
      Rails.logger.info "Error **** merging users >>> #{error&.inspect} >>> #{error&.backtrace} >>> #{error&.message}"
    end
  end

  def move_child_resources_to_parent(children, parent_user, account)
    children_ids = children.map(&:id)
    move_accessory_attributes children_ids, parent_user, account
    move_helpdesk_activities children_ids, parent_user, account
    move_itil_activities children_ids, parent_user, account
    move_polymorphic_objects children_ids, parent_user, account
  end

  def move_accessory_attributes(children_ids, parent_user, account)
    move_each_of(%w(google_contacts user_credentials), children_ids, parent_user, account)
  end

  def move_helpdesk_activities(children_ids, parent_user, account)
    account.tickets.update_all_in_batches({requester_id: parent_user.id}, ['requester_id in (?)', children_ids], {
        batch_size: BATCH_LIMIT,
        exec_method_name: {update_dependendancy_tables_and_service: [parent_user.email], manual_publish_to_rmq: ['update', RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {manual_publish: true}], push_to_central_v2: nil }
    })
    move_each_of(["notes"], children_ids, parent_user, account)
  end

  def move_pcr_activities(children_ids, parent_user, account)
    [:problems, :itil_changes, :releases].each do |mod| #release will never be created by a requester. We will always take current user as requester
      account.send(mod).update_all_in_batches({requester_id: parent_user.id}, ['requester_id in (?)', children_ids], {
          batch_size: BATCH_LIMIT,
          exec_method_name: { send_to_esv2_and_central: nil }
      })
    end
  end

  def move_itil_activities(children_ids, parent_user, account)
    move_pcr_activities children_ids, parent_user, account
    move_each_of(%w(itil_notes config_items itil_vendors cmdb_locations assignment_histories), children_ids, parent_user, account) # task not needed as we allow only an agent to add task and the user is not shown anywhere
    # move_approvals(children_ids) #same validation here as well
    move_cab_members(children_ids, parent_user, account) # in this case we need to check for if record exist condition
    move_requested_for(children_ids, parent_user, account)
    move_dept_head_and_prime_user(children_ids, parent_user, account)
    move_reporting_manager(children_ids, parent_user, account)
    move_scheduler(children_ids, parent_user, account)
    move_contracts(children_ids, parent_user, account)
  end

  def move_scheduler(children_ids, parent_user, account)
    handlers = Itil::ScheduleHandler.where({account_id: account.id})
    handlers.each do |handler|
      data = handler.handler_data
      next unless data["helpdesk_ticket"]
      requester_id = data["helpdesk_ticket"]["requester_id"] if data["helpdesk_ticket"]
      if children_ids.include?(requester_id.to_i)
        handler.handler_data["helpdesk_ticket"]["requester_id"] = parent_user.id
        handler.save
      end
    end
  end

  def move_dept_head_and_prime_user(children_ids, parent_user, account)
    account.departments.update_all_in_batches({ head_id: parent_user.id }, [ "head_id in (?)", children_ids ], { exec_method_name: { push_to_central_v2: nil }})
    update_by_batches(account.departments, "prime_user_id", ["prime_user_id in (?)", children_ids], parent_user)
  end

  def move_requested_for(children_ids, parent_user, account)
    update_by_batches(account.itil_tickets, "requested_for", ["requested_for in (?)", children_ids], parent_user)
  end

  def move_reporting_manager(children_ids, parent_user, account)
    # ContactFieldData.update_all({ContactFieldData.reporting_manager => parent_user.id}, ["account_id = ? AND #{ContactFieldData.reporting_manager} in (?) AND user_id != ?", account.id, children_ids, parent_user.id])
    ContactFieldData.where({:account_id => account.id, ContactFieldData.reporting_manager => children_ids}).update_all({ContactFieldData.reporting_manager => parent_user.id})
  end

  def move_cab_members(children_ids, parent_user, account)
    update_by_batches(account.agent_groups, "user_id", ["user_id in (?) and group_id NOT IN (?)", children_ids, parent_user.agent_groups.map(&:group_id)], parent_user)
    AgentGroup.where(["user_id in (?) AND account_id = ?", children_ids, account.id]).delete_all
  end

  def move_contracts(children_ids, parent_user, account)
    ["requester_id", "approver_id"].each do |element|
      update_by_batches(account.renewals, element, ["#{element} in (?)", children_ids], parent_user)
    end
  end

  def move_polymorphic_objects(children_ids, parent_user, account)
    [VOTE_OPTIONS, TAG_OPTIONS, APPROVALS].each do |options|
      if options[:object] == 'approvals' && Account.current.approvals_writes_to_service?
        bulk_update_approvals_in_service(children_ids, parent_user)
      else
        update_polymorphic(children_ids, options, parent_user, account)
      end
    end
  end

  #Moving relations by batches of 500
  def update_by_batches(items, dependent_id, conditions, parent_user)
    begin
      records_updated = items.where(conditions).limit(BATCH_LIMIT).update_all({dependent_id.to_sym => parent_user.id})
    end while records_updated == BATCH_LIMIT
  end

  def move_each_of(arr = [], children_ids, parent_user, account)
    arr.each do |relation|
      if %w(cmdb_locations config_items).include?(relation)
        account.send(relation).update_all_in_batches({ user_id: parent_user.id }, [ "user_id in (?)", children_ids ], { exec_method_name: { push_to_central_v2: nil }})
      elsif %w(assignment_histories).include?(relation)
        account.send(relation).update_all_in_batches({ user_id: parent_user.id }, [ "user_id in (?)", children_ids ])
      else
        update_by_batches(account.send(relation), "user_id", ["user_id in (?)", children_ids], parent_user)
      end
    end
  end

  # We move attributes of target users to the parent user if the parent user does not have it.
  # Then we nullify that attribute for that particular target user alone.
  #["twitter_id", "avatar", "time_zone", "phone", "mobile", "fb_profile_id", "address", "external_id", "job_title", "language", "description", "customer_id"]
  def move_if_exists(user_att, children, parent_user)
    user_att.each do |att|
      if parent_user.send(att).blank?
        related = children.detect { |i| i.send(att).present? }
        unless related.nil?
          # next if att.eql?("reporting_manager_id") && [parent_user.id].concat(children.map(&:id)).include?(related.send(att)) #to avoid self to be associated as reporting manager
          parent_user.send("#{att}=", related.send(att))
          related.send("#{att}=", nil) unless ["avatar", "ad_user"].include?(att)
          #avatar is a has_one relation and hence will error out without the check
        end
      end
    end
  end

  def user_attributes(account)
    User::USER_SECONDARY_ATTRIBUTES + account.contact_form.all_custom_contact_fields.map(&:name)
  end

  # We are doing this as a user should not have multiple monitorships/votes for the same topic/forum etc.
  # We are moving the ones not present in the parent and deleting the ones that are repeated in the target.
  # We are not moving them in batches due to this
  def update_polymorphic(children_ids, options, parent_user, account)
    update_ids, delete_ids = [], []
    options[:types].each do |obj|
      current_children_objects  = account.send(options[:object]).where({options[:user] => children_ids, options[:poly_type] => obj})
      current_parent_object_ids = parent_user.send(options[:object])
                                    .select(options[:poly_id])
                                    .where({options[:poly_type] => obj})
                                    .collect{|x| x.send(options[:poly_id])}
      current_children_objects.each do |child|
        if current_parent_object_ids.include?(child.send(options[:poly_id]))
          delete_ids << child.id
        else
          update_ids << child.id
          current_parent_object_ids << child.send(options[:poly_id])  # If multiple children have votes/mons. for the same poly_id
        end
      end
    end

    if update_ids.present?
      if options[:object].to_sym == :approvals
        account.approvals.update_all_in_batches({ options[:user] => parent_user.id }, { id: update_ids }, {exec_method_name: { push_to_central_v2: nil }})
      else
        account.send(options[:object]).where({ id: update_ids }).update_all({ options[:user] => parent_user.id })
      end
    end

    options[:class_name].constantize.where({id: delete_ids, account_id: account.id}).destroy_all if delete_ids.present?
  end

  def bulk_update_approvals_in_service(children_ids, parent_user)
    params = {
      parent_user: parent_user.id,
      child_users: children_ids,
      types: APPROVALS[:types]
    }
    ::Approval::ApprovalActionService.call(params: params, action: :merge_user_approvals)
  end
end
