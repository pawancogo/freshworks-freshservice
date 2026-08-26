module TestCaseMethods
  def parse_response(response)
    JSON.parse(response)
    rescue
  end

  def skip_bullet
    original_value = Bullet.enable?
    Bullet.enable = false
    yield
  ensure
    Bullet.enable = original_value
  end

  def exceed_failed_login_count(value, rewind_updated_at = false)
    original_value = @agent.failed_login_count
    updated_at = @agent.updated_at
    new_updated_at = UserSession.failed_login_ban_for.seconds.ago - 1.minute
    @agent.update_attribute(:failed_login_count, value)
    @agent.update_column(:updated_at, new_updated_at) if rewind_updated_at
    yield original_value, value
  ensure
    @agent.update_attribute(:failed_login_count, original_value) if @agent.reload.failed_login_count == value
    @agent.update_column(:updated_at, updated_at) if rewind_updated_at && @agent.updated_at.to_s == new_updated_at
  end

  def set_password_expiry(value)
    @agent.update_attribute(:failed_login_count, 0)
    original_value = @agent.password_expiry
    @agent.set_password_expiry(password_expiry_date: value)
    yield
  ensure
    @agent.set_password_expiry(password_expiry_date: original_value)
  end

  def sidekiq_inline
    require 'sidekiq/testing'
    Sidekiq::Testing.inline! do
      yield
    end
  end

  def stub_current_account
    allow_any_instance_of(Account).to(receive(:current).and_return(@account))
    yield
  ensure
  end

  def without_proper_fd_domain
    domain = DomainMapping.create(account_id: @account.id, domain: 'support.junk.com')
    original_value = host
    host!('support.junk.com')
    yield
  ensure
    host!(original_value)
    domain.destroy
  end

  def remove_wrap_params
    @old_wrap_params = @controller._wrapper_options
    @controller._wrapper_options = ActionController::ParamsWrapper::Options.from_hash(format: [])
  end

  def set_wrap_params
    @controller._wrapper_options = @old_wrap_params
  end

  def stub_const(parent, const, value, &_block)
    const = const.to_s
    old_value = parent.const_get(const)
    parent.const_set(const, value)
    yield
  ensure
    parent.const_set(const, old_value)
  end

  def request_params
    { version: 'v2', format: :json }
  end

  def match_json(json)
    if [400, 409, 422].include?(response.status) && json.is_a?(Array)
      json = {
        description: ErrorConstants::ERROR_MESSAGES[:validation_failure],
        errors: json
      }
    end
    response.body.must_match_json_expression json
  end

  def match_custom_json(response, json)
    response.must_match_json_expression json
  end

  # pass params that are to be wrapped by controller name for 'wrapped'
  # and the rest like 'id' for 'unwrapped'
  def construct_params(unwrapped, wrapped = false)
    params_hash = request_params.merge!(unwrapped)
    if wrapped
      wrapped_params = wrap_cname(wrapped)
      @request.env['RAW_POST_DATA'] = wrapped.to_json
      params_hash.merge!(wrapped_params)
    end
    return { params: params_hash }
  end

  def controller_params(params = {}, query_string = true)
    remove_wrap_params

    # Stringifying the values as controller params are going to be used as query params in only GET & PUT request.
    params.each { |k, v| params[k] = v.is_a?(Array) ? v : "#{v}" } if query_string
    return { params: request_params.merge(params) }
  end

  def get_export_params(module_type = 'PROBLEM', cont_name = 'problem/problems')
    ActionController::Parameters.new(
      format: 'json',
      date_filter: 30,
      export_fields: export_fields,
      custom_fields: {},
      data_hash: default_data_hash,
      state_filter: 'created_at',
      workspace_id: nil,
      version: 'private',
      type: module_type,
      controller: cont_name,
      action: 'export',
      problem: export_problem_params(module_type),
      start_date: Time.zone.now,
      end_date: 2.days.from_now.to_s,
      filter: 'all'
    )
  end

  def export_fields
    {
      requester_info: 'Requester',
      subject: 'Subject',
      status_name: 'Status',
      priority_name: 'Priority',
      group_name: 'Group',
      owner: 'Agent Name',
      department_name: 'Department',
      display_id: 'Problem Id'
    }
  end

  def default_data_hash
    [
      { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' },
      { condition: 'agent_id', operator: 'is_in', value: ['-1', '0'], type: 'default' },
      { condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }
    ]
  end

  def export_problem_params(module_type)
    ActionController::Parameters.new(
      format: 'csv',
      date_filter: 30,
      export_fields: ActionController::Parameters.new(export_fields),
      custom_fields: ActionController::Parameters.new({}),
      data_hash: problem_data_hash,
      state_filter: 'created_at',
      workspace_id: nil,
      export_type: module_type.downcase,
      exporter_type: :itil,
      skip_fields_check: true,
      advanced_data_hash: nil
    )
  end

  def problem_data_hash
    [
      ActionController::Parameters.new(
        condition: 'status',
        operator: 'is_in',
        value: '1',
        ff_name: 'default'
      ).permit!,
     ActionController::Parameters.new(
      condition: 'owner_id',
      operator: 'is_in',
      value: '-1,0',
      ff_name: 'default'
    ).permit!,
    ActionController::Parameters.new(
      condition: 'created_at',
      operator: 'is_greater_than',
      value: 'six_months',
      ff_name: 'default'
    ).permit!
   ]
  end

  def add_content_type
    @headers ||= {}
    @headers['CONTENT_TYPE'] = 'application/json'
  end

  def white_space
    ' ' * 300
  end

  def get_key(key)
    newrelic_begin_rescue { $rate_limit.get(key) }
  end

  def remove_key(key)
    newrelic_begin_rescue { $rate_limit.del(key) }
  end

  def set_key(key, value, expires = 86_400)
    newrelic_begin_rescue do
      $rate_limit.set(key, value)
      $rate_limit.expire(key, expires) if expires
    end
  end

  def api_key
    Redis::RedisKeys.key(:api_throttler, 'localhost.freshpo.com')
  end

  def v2_api_key(account_id = @account.id)
    Redis::RedisKeys.key(:api_throttler_v2, account_id)
  end

  def account_key
    Redis::RedisKeys.key(:account_api_limit, @account.id)
  end

  def default_key
    Redis::RedisKeys::DEFAULT_API_LIMIT
  end

  def plan_key(id)
    Redis::RedisKeys.key(:plan_api_limit, id)
  end

  EOL = "\015\012"  # "\r\n"
  # Encode params and image in multipart/form-data.
  def encode_multipart(params, image_param = nil, image_file_path = nil, content_type = nil, encoding = true)
    headers = {}
    parts = []
    boundary = '234092834029834092830498'
    params.each_pair do |key, val|
      if val.is_a? Hash
        val.each_pair do |child_key, child_value|
          parts.push %(Content-Disposition: form-data; ) + %(name="#{key}[#{child_key}]"#{EOL}#{EOL}#{child_value}#{EOL})
        end
      elsif val.is_a? Array
        val.each do |x|
          parts.push %(Content-Disposition: form-data; ) + %(name="#{key}[]"#{EOL}#{EOL}#{x}#{EOL})
        end
      else
        parts.push %(Content-Disposition: form-data; ) + %(name="#{key}"#{EOL}#{EOL}#{val}#{EOL})
      end
    end
    if image_param
      image_part = \
        %(Content-Disposition: form-data; name="#{image_param}"; ) + %(filename="#{File.basename(image_file_path)}"#{EOL}) + %(Content-Type: #{content_type}#{EOL}#{EOL})
      file_read_params = encoding ? [image_file_path, encoding: 'UTF-8'] : [image_file_path]
      image_part << File.read(*file_read_params) << EOL
      image_part = image_part.force_encoding('BINARY') if image_part.respond_to?(:force_encoding) && encoding
      parts.push(image_part)
    end
    body = parts.join("--#{boundary}#{EOL}")
    body = "--#{boundary}#{EOL}" + body + "--#{boundary}--" + EOL
    headers['CONTENT_TYPE'] = "multipart/form-data; boundary=#{boundary}"
    [headers, body.scrub!]
  end
end

def create_whitelisted_ips(agent_only = false)
  WhitelistedIp.destroy_all
  @account.make_current
  @account.reload
  wip = @account.build_whitelisted_ip
  wip.load_ip_info('127.0.1.1')
  wip.update('enabled' => true, 'applies_only_to_agents' => agent_only,
                        'ip_ranges' => [{ 'start_ip' => '127.0.1.1', 'end_ip' => '127.0.1.10' }])
end

  def stub_access_control(advanced = true)
    if advanced
      allow_any_instance_of(Account).to(receive(:advanced_access_control_enabled?).and_return(true))
    end
  end

  def unstub_access_control
    allow_any_instance_of(Account).to(receive(:advanced_access_control_enabled?).and_return(false))
  end

  def stub_business_agent_addon(limit_reached = false)
    allow_any_instance_of(Account).to(receive(:subscribed_business_agent_licenses).and_return(Account.current.business_agent_count + 1))
    allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
    allow_any_instance_of(ApiUserHelper).to(receive(:business_agent_limit_reached?).and_return(false))
  end

  def stub_oncall_features
    allow_any_instance_of(Account).to(receive(:oncall_scheduling_enabled?).and_return(true))
    allow_any_instance_of(Ocs::Worker::UpdateWorkspace).to(receive(:enqueue).and_return(false))
  end

  def add_users_to_primary_workspace
    @account.technicians.each do |user|
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Account.current.workspaces.primary_workspace.display_id}).call
      end
      user.workspace_privileges.create({ workspace_id: Account.current.workspaces.primary_workspace.display_id})
    end
  end

  def create_base_workspaces
    primary_workspace = @account.esm_cloud_type? ? { name: 'HR', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: true, display_id: 2 } : { name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: true , display_id: 2}
    @account.workspaces.create({ name: 'Global Settings', account_id: @account.id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE })
    @account.workspaces.create(primary_workspace)
  end

  def map_email_config
    email = @account.email_configs.first
    email.workspace_id = @account.workspaces.primary_workspace.display_id
    email.save!
  end

  def unmap_email_config
    email = @account.primary_email_config
    email.workspace_id = nil
    email.save!
  end

  def clear_workspace_email_notifications
    notification_types = [EmailNotification::AGENT_ADDED_TO_WORKSPACE, EmailNotification::AGENT_REMOVED_FROM_WORKSPACE, EmailNotification::WORKSPACE_DELETED]
    @account.email_notifications.where(notification_type: notification_types).destroy_all
  end

  def seed_workspace_email_notifications
    notification_types = [EmailNotification::AGENT_ADDED_TO_WORKSPACE, EmailNotification::AGENT_REMOVED_FROM_WORKSPACE, EmailNotification::WORKSPACE_DELETED]
    @account.email_notifications.where(notification_type: notification_types)&.destroy_all
    workspace_notifications = [
      {
        notification_type: EmailNotification::AGENT_ADDED_TO_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />You have been added as an agent to {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).<br /><br />Click <a href="{{activation_url}}">here</a> to go to your account.<br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
        agent_subject_template: 'Added to {{workspace_name}} workspace in {{service_desk_name}}'
      },
      {
        notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi,<br /><br />You have been removed as an agent from {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).</p>",
        agent_subject_template: 'Removed from {{workspace_name}} workspace in {{service_desk_name}}'
      },
      {
        notification_type: EmailNotification::WORKSPACE_DELETED,
        account_id: @account&.id,
        workspace_id: 1,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br /> {{workspace_name}} workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
                             Freshservice Customer Support</p>',
        agent_subject_template: 'Workspace deleted in {{service_desk_name}}'
      }
    ]

    Itil::EmailNotification.seed_many(:account_id, :notification_type, workspace_notifications)
  end

include TestCaseMethods
