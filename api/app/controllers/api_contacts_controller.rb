class ApiContactsController < ApiApplicationController
  include Freshid::V2::HelperMethods
  include FilterHelper
  include UserDepartmentHelper
  include UserLocationHelper
  include UserDepartmentLocationValidator
  include NewGenPmUserMethods
  include Itil::RequestersHelper
  include StrongParams::User
  include UserPermissionConcern
  include Search::V2::AbstractController
  include ContactBulkActionConcern
  include ExportCsvUtil
  include ExportHelper
  include DefaultLocaleConcern
  include ::PortalSelector::ControllerMethods

  around_replica_for(actions: %i[index get_ids get_tab_count])
  # To handle rails 5 deep munge conversion to include conversion of
  # empty array to nil, so our validations are handled properly
  prepend_before_action :handling_for_deep_munge, only: [:create, :update]
  before_action :delegator_validation, only: [:create, :update]
  before_action :validate_make_agent_params, :validate_agent_and_contact_privilege, :remove_pm_license_from_cache, only: :convert_to_agent
  before_action :set_children_users, :check_limits, :validate_primary_user, :validate_target_users_alias, only: :merge
  before_action :check_action_specific_privileges, only: [:show, :index]
  before_action :validate_request, only: [:delete_multiple, :unblock_multiple, :invite_multiple, :restore_multiple]
  before_action :validate_current_instance, only: [:forget, :restore, :destroy, :merge]
  before_action_for_account :validate_merge_request, mode: :msp, only: :merge
  before_action :validate_filter_params, only: [:index, :es_search]
  before_action :validate_for_move_workspace, only: [:move_workspace]
  before_action_for_account :validate_convert_to_agent_for_msp, mode: :msp, only: :convert_to_agent
  before_action :validate_restore_eligibility, only: [:restore]
  before_action_for_account :validate_reactivate_for_msp, mode: :msp, only: %i[restore restore_multiple]
  before_action :set_locale, only: [:configure_export, :timeline]
  before_action :check_export_privilege, only: [:configure_export, :export]
  skip_before_action :load_object, :initialize_search_parameters, :after_load_object, :before_load_object, only: [:get_user_by_ids, :timeline]

  def index
    if(BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys::USER_INDEX_OFFSET_RESTRICTION) || current_account.user_api_offset_restriction? || NewFeature.greater_than?(:user_api_offset_restriction, Account.current.id))
      curr_count = BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:account_user_counter, current_account.id))
      if params[:per_page] && params[:page] && curr_count && (curr_count.to_i < (params[:per_page].to_i * (params[:page].to_i - 1)))
        # ListMetaBuilder should not support array format. sets empty paginated activerecord in items
        @items = scoper.none.paginate(page: page, per_page: per_page)
      else
        super
      end
    else
      super
    end
    return render_service_errors(@service_errors) if @service_errors
    render_options = {view: blueprint_view, root: :requesters}
    render_options[:meta] = ListMetaBuilder.new(@items) if private_api?
    render_blueprint(UserBlueprint, @items, render_options)
  end

  def show
    super
    render_blueprint(UserBlueprint, @item, {view: blueprint_view, root: :requester})
  end

  def create
    assign_protected
    build_department_attributes
    build_workspace_users_attributes
    user_params = params[cname]
    user_params[:custom_field] = @custom_fields if @custom_fields.present?
    user_params[:user_emails_attributes] = build_user_emails_attributes if @email_objects.any?
    user_create_sobj = UserCreateService.new({user_params: user_params})
    @item = user_create_sobj.call
    if @item
      render_blueprint(UserBlueprint, @item, {view: blueprint_view, root: :requester}, 201, send(:api_contact_url, @item.id))
    else
      @item = user_create_sobj.user
      render_custom_errors
    end
  end

  def update
    assign_protected
    build_department_attributes
    build_workspace_users_attributes
    user_params = params[cname]
    user_params[:custom_field] = @custom_fields if @custom_fields.present?
    user_params[:user_emails_attributes] = build_user_emails_attributes if @email_objects.any?
    user_params[:skip_freshid] = true if @item.deleted?
    user_update_sobj = UserUpdateService.new({ user_params: user_params, user_id: @item.id, sec_emails_param: @sec_emails, update_via_api: true, portal_selection: current_portal_selection })
    result = user_update_sobj.call
    @item = user_update_sobj.user
    unless result
      render_custom_errors
    else
      @item.reload
      @item.assign_attributes(params[cname].slice(*User::freshid_user_attributes_const)) if freshid_attr_present? && !@item.deleted?
      render_blueprint(UserBlueprint, @item, {view: blueprint_view, root: :requester})
    end
  end

  def destroy
    @item.deactivate_contact!
    head(204)
  end

  def forget
    if @item.forgotten?
      head 404
    elsif @item.forget
      head 204
    else
      render_errors(@item.errors)
    end
  end

  def toggle_opt_out_of_analytics
    if @item.toggle_opt_out_of_analytics
      render_data({ analytics_opt_in: !@item.analytics_disabled? }, status: :ok)
    else
      render_request_error(:opt_out_of_analytics_failed, 400)
    end
  end

  def convert_to_agent
    occasional = params.fetch(:occasional, true).to_s.to_bool
    if @item.make_agent(occasional: occasional)
      @agent = Agent.find_by(user_id: @item.id)
      view = private_api? ? :private_api : :api_v2
      render_blueprint(AgentBlueprint, @agent, {view: view, root: :agent})
    else
      render_errors(@item.errors)
    end
  end

  def restore
    if Account.current&.login_with_alias?
      taken_alias_emails = validate_user_aliases(@item)
      render_request_error(:alias_passed_instead_email, 400, {alias_emails: taken_alias_emails.join(', ')}) && return unless taken_alias_emails.empty?
    end
    @item.reactivate_contact!
    @item.reload
    render_blueprint(UserBlueprint, @item, {view: :api_v2, root: :requester})
  end

  def get_tab_count
    scoper = strategies_scoper
    user_count_by_tab = User.get_requesters_count_by_tab(scoper)
    @json_response = {}
    Itil::RequestersHelper::REQUESTER_TABS_LIST.each { |tab| @json_response[tab] = user_count_by_tab["#{tab}_count"] }
    @json_response = @json_response.to_json
    render "/json_response"
  end

  def timeline
    before_time = params[:before].presence || (Time.now.utc.to_f * 1000).to_i
    since_time = params[:since].presence || (1.year.ago.utc.to_f * 1000).to_i

    result = FreshpipeServices::BaseService.new.from_consumer(:activity_serv, :requester, {
      object_type: :requester,
      object_id: params[:id],
      account_id: Account.current.id,
      agent: current_user,
      since: since_time,
      before: before_time,
      start_token: params[:next_page_token],
      type: params[:type]
    })
    raise Result::Error.new(code: :service_unavailable, message: 'Error from Hypertrail Service or Transformer') if result.nil?

    render_data(result)
  end

  def self.wrap_params
    ContactConstants::WRAP_PARAMS
  end

  def get_ids
    email_ids = JSON.parse(params["emails"])
    user_ids = current_account.users.select([:id, :helpdesk_agent, :email]).where(email: email_ids).inject({}) do |hash, user|
      hash[user.email] = {id: user.id, helpdesk_agent: user.helpdesk_agent}
      hash
    end
    @json_response = { user_ids: user_ids }.to_json
    render "/json_response"
  end

  def merge
    begin
      children_depts = []
      target_users_emails = []
      @children.each do |child|
        target_users_emails << child.email
        children_depts << child.department_users.map(&:department_id)
        @item.department_head ||= child.department_head # deleting child will reset privileges, hence capturing department_head here
        @item.change_department_head ||= child.change_department_head
        child.deleted = true
        child.user_emails.update_all({ user_id: @item.id, primary_role: false, verified: @item.active?})
        child.email = nil
        child.parent_id = @item.id
        child.save
      end
      @item.department_users_attributes = {department_id: children_depts.flatten.uniq.join(","), build_only: true}
      @item.save
      MergeRequesters.new().perform(account_id: current_account.id, parent: @item.id, children: @children.map(&:id), child_user_emails: target_users_emails)
      @item.reload
      render_blueprint(UserBlueprint, @item, {view: :api_v2, root: :requester})
    rescue => e
      Rails.logger.info "message: #{e&.message} *** backtrace :- #{e&.backtrace}"
    end
  end

  def delete_multiple
    SidekiqWorker.enqueue(UserDeactivation::BulkRequesterDeactivation, { ids: @ids, client_ip: Thread.current[:client_ip]})
    head :accepted
  end

  def unblock_multiple
    response = unblock_users(@ids)
    @json_response = response.to_json
    render '/json_response', status: :accepted
  end

  def restore_multiple
    response = restore_users(@ids)
    @json_response = response.to_json
    render '/json_response', status: :accepted
  end

  def invite_multiple
    processed_users = []
    @ids.each do |user_id|
      user = current_account.all_contacts.find_by(id: user_id)
      next if user.blank? || user.active? || user.primary_email.blank? || user.deleted? || user.system_user?

      if current_account.multiple_portals_itsm_enabled?
        result = ::PortalSelector.resolve_accessible(user)
        user.enqueue_activation_email(nil, result.portal) unless result.skip_email
      else
        workspace = user.member_workspaces.first
        workspace.blank? ? user.enqueue_activation_email : user.enqueue_activation_email(nil, workspace.portal)
      end
      processed_users << user_id
    rescue => e
      Rails.logger.error("Account id: #{current_account.id} :: Error while sending activation email to user id: #{user_id} :: #{e.message}")
    end
    Rails.logger.info("Account id: #{current_account.id} :: Activation email sent to user ids: #{processed_users}")
    head :accepted
  end

  def es_search
    render_options = { view: blueprint_view, root: :requesters }

    begin
      search(esv2_contacts_models)
      meta_data = ListMetaBuilder.new(@result_set).as_json.merge(source: Workspace::ES_SOURCE)
    rescue => e
      Rails.logger.error "es_search exception - acc_id #{Account.current.id} - #{e.message} - #{e.backtrace.first}"
      search_term = RailsFullSanitizer.sanitize(params[:q].strip)
      @result_set = scoper.where(
        'name LIKE :query OR email LIKE :query OR phone LIKE :query OR mobile LIKE :query',
        query: "%#{search_term}%"
      ).order(get_sort_order || 'users.name').paginate(page: page, per_page: per_page)
      meta_data = ListMetaBuilder.new(@result_set).as_json.merge(source: Workspace::FALLBACK_SOURCE)
    end

    render_options[:meta] = meta_data
    render_blueprint(UserBlueprint, @result_set, render_options)
  end

  def move_workspace
    params[cname][:belongs_to_workspace_ids] = [params[cname].delete(:target_workspace_id)]
    @email_objects = {}
    params[cname][:department_ids] = []
    params[cname][:reporting_manager_id] = nil
    params[cname][:location_id] = nil
    params[cname][:updated_at] = Time.now.utc
    update
  end

  def configure_export
    requester_fields = export_customer_fields("contact").map { |field| field.slice(:label, :value, :default_field) }
    @json_response = { export_fields: requester_fields }.to_json
    render "/json_response"
  end

  def export
    unless Account.current.old_sandbox?
      allowed_fields = export_customer_fields('contact').map { |cf_fld| cf_fld[:value] }
      permit_export_params(params[cname], allowed_fields)
    end
    additional_options = { user: current_user.id, all_contacts: params[cname][:all_contacts], client_ip: Thread.current[:client_ip] }
    @json_response = export_common(params[cname], ExportContact, additional_options)
    render '/json_response', status: :accepted
  end

  def verify_email
    render_errors({ email: I18n.t('contacts.email_cant_be_primary') }, {code: :email_cant_be_primary}) and return if @item.verified_emails.exists? || @item.primary_email.email.eql?(params[:email])
    user_mail = @item.user_emails.find_by(email: params[:email])
    log_and_render_404 and return unless user_mail
    @item.reset_primary_email(user_mail.id)
    update_secondary_emails_to_freshid(user_mail.user)
    head :no_content
  end

  def get_user_by_ids
    ids = params[:q]
    if ids.blank? || ids.flatten.blank?
      @json_response = { success: true, results: [] }.to_json
    else
      @user_list = get_user_details_by_ids(ids)
      @json_response = { success: true, results: @user_list }.to_json
    end
    render "/json_response"
  end

  private

  def get_user_details_by_ids(ids)
    id_array = ids.is_a?(String) ? ids.split(',') : ids
    ::Account.current.all_users
             .where(id: id_array.filter_map { |id| id.to_i if id.present? })
             .select('id, name')
             .collect do |u|
      { id: u.id, name: u.name }
    end
  end

  def export_permitted_keys(allowed_fields)
    key = super(allowed_fields)
    key << :all_contacts
    key
  end

  def check_export_privilege
    render_request_error(:access_denied, 403) unless current_user.privilege?(:export_contacts,  options: {check_for_any_workspace: true})
  end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def validate_current_instance
      return unless Account.current.is_sandbox? || Account.current.current_instance&.cloned?

      @response_data = { message: 'action not supported in sandbox' }
      render '/response', status: :forbidden
    end

    def permit_params
      params[nscname] = params[nscname].permit(*accessible_permit_keys)
    end

    def admin_module
      true
    end

    # method handling the GlobalOnlyModuleValidationConcern including from strategy
    def mod
      :associated_users
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless [:index].include?(action)
      return permissible_workspace_ids.present?
    end

    def allowed_to_access?
      (create? && ember_source?) ?  api_current_user.privilege?(:helpdesk_actions) : super
    end

    # Same as http://apidock.com/rails/Hash/extract! without the shortcomings in http://apidock.com/rails/Hash/extract%21#1530-Non-existent-key-semantics-changed-
    # extract the keys from the hash & delete the same in the original hash to avoid repeat assignments
    def validatable_delegator_attributes
      params[cname].select { |key, value| (params[cname].delete(key); true) if ContactConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES.include?(key) }
    end

    def validate_request
      params.require(:ids)
      @ids = params[:ids].split(',').uniq
      render_request_error(:limit_reached, :bad_request, {count: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]}) and return if @ids.size > ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      render_request_error :invalid_requester_id, :bad_request, 400 unless scoper.where(id: @ids).count == @ids.size
    end

  def validate_merge_request
    # validate if @item and @children all belongs to a same workspace
    result = WorkspaceUser.where(user_id:  @children.map(&:id) << @item.id).select(:workspace_id).distinct.count == 1
    render_request_error(:invalid_workspace, :bad_request, {count: result}) unless result
  end

    def delegator_validation
      @custom_fields = params[cname][:custom_field]
      @item.assign_attributes(validatable_delegator_attributes) if @item.id
      delegator_params = {
        user_emails: @email_objects[:old_email_objects],
        secondary_emails: @email_objects[:secondary_emails],
        primary_email: @email_objects[:primary_email],
        department_ids: params[cname][:department_ids],
        department_head: params[cname][:department_head],
        reporting_manager_id: params[cname][:reporting_manager_id],
        location_id: params[cname][:location_id],
        belongs_to_workspace_ids: params[cname][:belongs_to_workspace_ids],
        custom_fields: @custom_fields,
        external_id: params[cname][:external_id],
        change_department_head: params[cname][:change_department_head],
        skip_mandatory_fields_validation: skip_mandatory_fields_validation?,
        is_update: update?,
        ticket_workspace_head_ids: params[cname][:ticket_workspace_head_ids],
        ticket_workspace_head: params[cname][:ticket_workspace_head]
      }
      contact_delegator = ContactDelegator.new(delegator_params, @item)
      render_custom_errors(contact_delegator, true) unless contact_delegator.valid?
    end

    def handling_for_deep_munge
      ParamsHelper.handle_deep_munge(params)
    end

  def collect_workspace_id
    belongs_ids = params.dig(cname, :belongs_to_workspace_ids)
    return params[:workspace_id] = belongs_ids.first if belongs_ids&.first.present?
    return params[:workspace_id] = params[:belongs_to_workspace_id] if params[:belongs_to_workspace_id].present?
    # TODO: below workspace_id query param handling should be removed after FE fully moved to belongs_to_workspace_id
    return params[:workspace_id] if params[:workspace_id].present?
    return if params[:id].blank?

    # For MSP, contacts are local resource. So when we deal with a contact directly without workspace_id param set,
    # we need to fetch the associated workspace and use that for scoping.
    # `associated_users` is used here since in some contexts, agents are considered as contacts and MSP should support it.
    current_account.associated_users.find_by(id: params[:id])&.tagged_workspace_id
  end

    def decorator_options
      super({ name_mapping: (@name_mapping || get_name_mapping) })
    end

    def get_name_mapping
      # will be called only for index and show.
      # We want to avoid memcache call to get custom_field keys and hence following below approach.
      custom_field = index? ? @items.first.try(:custom_field) : @item.custom_field
      custom_field.each_with_object({}) { |(name, value), hash| hash[name] = CustomFieldDecorator.display_name(name) } if custom_field
    end

    def before_load_object
      render_405_error(['GET']) && return if account.is_sandbox? && current_action?('forget')
    end

    def after_load_object
      if ContactConstants::NO_PARAM_ROUTES.include?(action_name) && params[cname].present?
        render_request_error :no_content_required, 400
        return false
      end
      @item.account = current_account if scoper.attribute_names.include?('account_id')

      action_scopes = ContactConstants::SCOPE_BASED_ON_ACTION[action_name] || {}
      action_scopes.each_pair do |scope_attribute, value|
        item_value = @item.send(scope_attribute)
        # No actions except forget can be perfomed over Merged & Deactivated contacts.
        # Only restore operation can be performed on Decativated contacts.
        if item_value != value || (@item.parent_id != 0 && !forget?)
          Rails.logger.debug "Contact id: #{@item.id} with #{scope_attribute} is #{item_value}"
          # Render 405 in case of update/delete as it acts on contact endpoint itself
          # And User will be able to GET the same contact via Show
          # other URLs such as contacts/id/make_agent will result in 404 as it is a separate endpoint
          update? || destroy? ? render_405_error(['GET']) : head(404)
          return false
        end
      end
    end

    def check_action_specific_privileges
      return unless (action_name == 'show' && @item.agent?) || (action_name == 'index' && params[:include_agents] == 'true')
      render_request_error(:access_denied, 403) if !user_has_view_contacts_privilege?
    end

  def user_has_view_contacts_privilege?
    current_user.privilege?(:view_agents)
  end

    def freshid_attr_present?
      User::freshid_user_attributes_const.any? { |attr| params[cname].key?(attr.to_s) }
    end

    def validate_make_agent_params
      params[cname].permit(WorkspaceStrategies::Helpers::Contact.fetch('make_agent_permit_keys'))
      return if blank_email?
    end

    def blank_email?
      render_request_error :inconsistent_state, 400 if @item.email.blank?
    end

    def accessible_permit_keys
      @contact_fields = is_assumed_user? ? Account.current.contact_form.contact_fields.select { |cf| cf.custom_field? } : current_user.editable_custom_contact_fields
      @name_mapping = CustomFieldDecorator.name_mapping(@contact_fields)
      custom_fields = @name_mapping.empty? ? [nil] : @name_mapping.values
      field = ContactConstants::CONTACT_FIELDS | ['custom_fields' => custom_fields]
      field |= Workload::Constants::WLM_USER_FIELDS if current_account.workload_management_enabled?
      field |= [:skip_mandatory_fields] if ember_create?
      # permitting image upload params only for private api.
      field |= [:image_avatar_data, avatar_attributes: avatar_permit_keys] if private_api?
      field |= WorkspaceStrategies::Helpers::Contact.fetch('additional_permit_keys')
      field
    end

    def validate_params
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert)
      ParamsHelper.assign_and_clean_params(ContactConstants::CLEAN_PARAMS_MAPPING, params[cname])
      prepare_array_fields(params[cname].keys.map(&:to_sym) & ContactConstants::PREPARE_ARRAY_FIELDS)
      contact = ContactValidation.new(params[cname], @item, string_request_params?, skip_mandatory_fields_validation?)
      render_custom_errors(contact, true)  unless contact.valid?(action_name.to_sym)
    end

    def ember_create?
      @ember_create ||= ember_source? && create?
    end

    # To skip mandatory fields validations for ember new Tickets,Problem and change
    # requester flow creation via modal
    def skip_mandatory_fields_validation?
      @skip_mandatory_fields_validation ||= ember_create? && params[cname].delete(:skip_mandatory_fields)
    end

    def sanitize_params
      errors = validate_depart_location_visibility(params)
      render_request_error(errors[:message], 400) && return if errors.present?
      params_hash = params[cname]
      params_hash = Helpdesk::HtmlSanitizer.sanitize_hash(params_hash)
      # email has to be saved in downcase to maintain consistency between user_emails table and users table
      params_hash[:email].downcase! if params_hash[:email]

      @email_objects = {}
      if current_account.login_with_alias?
        if params_hash.key?(:secondary_emails)
          @sec_emails = params_hash[:secondary_emails].uniq
        else
          @sec_emails = @item.user_emails.where(primary_role: false).map(&:email) if update?
        end
      end
      construct_all_emails(params_hash) if  (params_hash.key?(:email) || params_hash.key?(:secondary_emails))
      params_hash[:department_ids] = [] if action_name.eql?('update') && params_hash.key?(:department_names) && params_hash[:department_names].blank? && params_hash[:department_ids].nil?
      params_hash[:department_ids] = get_department_ids(params_hash[:department_names]) if params_hash[:department_names].present? && params_hash[:department_ids].nil?
      params_hash.delete(:department_names)
      params_hash[:location_id] = nil if action_name.eql?('update') && params_hash.key?(:location_name) && params_hash[:location_name].blank? && params_hash[:location_id].nil?
      params_hash[:location_id] = get_location_id(params_hash[:location_name]) if params_hash[:location_name].present? && params_hash[:location_id].nil?
      params_hash.delete(:location_name)
      params_hash[:department_ids] = params_hash[:department_ids].try(:uniq) if params_hash[:department_ids]
      sanitize_custom_fields(params_hash[:custom_fields]) if params_hash[:custom_fields].present?
      ParamsHelper.assign_checkbox_value(
        params_hash[:custom_fields],
        current_account.contact_form.custom_checkbox_fields.map(&:name)
      ) if params_hash[:custom_fields]
      ParamsHelper.assign_and_clean_params({
        custom_fields: :custom_field
        }, params_hash)
    end

    def sanitize_custom_fields(custom_fields)
      text_input_custom_fields = current_account.contact_form.all_custom_fields_by_type(ContactConstants::TEXT_INPUT_CUSTOM_FIELD_TYPES).map(&:name).map(&:to_s)
      # sanitize values for text input custom fields like text, paragraph and phone number
      # before sanitize:
      # "<script>alert("I am alert");</script>"
      # after sanitize:
      # "alert("I am alert");"
      custom_fields.each do |field_name, field_value|
        custom_fields[field_name] = RailsFullSanitizer.sanitize(field_value) if text_input_custom_fields.include?(field_name.to_s)
      end
    end

    def construct_all_emails(params_hash)
      all_emails = []
      all_emails = params_hash.delete(:secondary_emails) || (@item&.secondary_emails&.split(', ') || [])
      all_emails.map!(&:downcase).uniq!
      # If an existing user has an uppercase email, save it in downcase to maintain constistency with user_emails table
      primary_email = params_hash.key?(:email) ? params_hash[:email] : @item.email.downcase
      @email_objects[:secondary_emails] = current_account.user_emails.where(email: all_emails)
      # render_request_error :"Email has already been taken", 409
      if primary_email
        @email_objects[:primary_email] = primary_email
        all_emails << primary_email
      end

      @email_objects[:old_email_objects] = current_account.user_emails.where(email: all_emails)
      @email_objects[:new_emails] = all_emails - @email_objects[:old_email_objects].collect(&:email)
    end

    def validate_filter_params
      if params.key?(:query)
        params[:query] = params[:query]&.strip
        params[:query] = params[:query][1..- 2].strip if params[:query] =~ /\"(.*)\"/
      end
      ParamsHelper.assign_and_clean_params(params_change_keys, params)
      params.permit(*ContactConstants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS, *ApiConstants::DEFAULT_SEARCH_FIELDS)
      @contact_filter = ContactFilterValidation.new(filter_validation_params, nil, string_request_params?)
      render_errors(@contact_filter.errors, @contact_filter.error_options) and return unless @contact_filter.valid?
      @db_query_params = @contact_filter.instance_variable_get("@query")
      @es_parsed_params = @contact_filter.instance_variable_get("@es_query")
      @sub_string_search = @contact_filter.instance_variable_get("@sub_string_search")
    end

  def filter_validation_params
    params.merge(channel_api: channel_api?, has_user_context: request.headers['run-as-user'].present?)
  end

    def params_change_keys
      {
        work_phone_number: :phone,
        mobile_phone_number: :mobile
      }
    end

    def load_objects
      # preload(:flexifield) will avoid n + 1 query to contact field data.
      if @es_parsed_params
        begin
          @items = es_model_filter(es_filter_options)
        rescue Exception => e
          Rails.logger.info("ES request timed out for account id #{Account.current.id} and user_id #{User.current.id}")
          NewRelic::Agent.notice_error(e)
          @items = db_contacts_filter
        end
      else
        # @es_parsed_params is nil, when query param -> params[:query] is not passed. hence execute the else part.
        filtered_contacts = contacts_filter(scoper).preload(:flexifield, :user_emails)
          if private_api?
            @items = filtered_contacts.order(get_sort_order || 'users.name').paginate(page: page, per_page: per_page)
          else
            pagy_contacts = filtered_contacts.order(get_sort_order || 'users.name')
            super pagy_contacts
          end
      end
    end

  def get_sort_order
    return unless params[:order_by] && params[:order_type]
    # sorting with unsupported fields apply default order_by name
    final_order = "#{ContactConstants::ORDER_BY_MAPPINGS[params[:order_by].upcase] || ContactConstants::ORDER_BY_MAPPINGS['NAME']} #{params[:order_type]}"
    # sort with full name (first name and last name). last_name stored in string_uc02 column
    final_order.concat(", string_uc02 #{params[:order_type]}") if params[:order_by] == 'name'
    final_order
  end

    def contacts_filter(contacts)
      @contact_filter.conditions.each do |key|
        clause = contacts.contact_filter(@contact_filter)[key.to_sym] || {}
        contacts = contacts.where(clause[:conditions]).joins(clause[:joins])
      end
      contacts
    end

    def db_contacts_filter
      resp = db_filter_validation(ApiSearchConstants::FQ_FALLBACK_SCHEMA, @db_query_params)
      return service_status if !resp.valid? || department_and_case?(resp.terms)
      query_str = transform_to_db_query(resp.terms)
      db_model_filter(db_filter_options(query_str))
    end

    def es_filter_options
      @es_params_not_required = true
      filter_options = {
        es_models: ApiSearchConstants::CONTACT_ASSOCIATIONS,
        doc_types: ['user'],
        fallback: true
      }
      if @sub_string_search
        filter_options[:context] = :cross_field_search
        filter_options[:freshquery] = @es_parsed_params.present? ? @es_parsed_params + " AND deleted: false" : "deleted: false"
        filter_options[:fallback] = false
      else
        filter_options[:context] = :full_text_search
        filter_options[:freshquery] = @es_parsed_params
        filter_options[:fallback] = true
        filter_options[:sort_by] = ApiSearchConstants::SORT_BY
        filter_options[:sort_direction] = ApiSearchConstants::SORT_DIRECTION
      end
      filter_options
    end

    def db_filter_options(query_str)
      filter_options = {
        query_str: query_str,
        preloader: [:flexifield, :user_emails],
        order_by: 'users.name'
      }
      filter_options[:scoper_join] = :department_users if query_str.match?(/department_id\s*[<>=|(is null)]/)
      filter_options
    end

    def transform_to_db_query(query)
      squote_hash = @contact_filter.instance_variable_get("@single_quote")
      query.gsub!(/department_id\s*:/, 'itil_department_users.department_id:')
      decode_db_query_param(query, squote_hash)
    end

  def scoper
    scope = strategies_scoper
    user_role = [nil]
    user_role << User::USER_TYPE_CODE[:guest_user] if %w(destroy forget).include?(action_name)

    # Filter out contacts from archived clients when workspace_id=0 or belongs_to_workspace_id=0
    if params[:belongs_to_workspace_id].present? && params[:belongs_to_workspace_id].to_i.zero?
      active_ws_ids = current_account.workspaces_from_cache_by_display_ids.keys
      scope = scope.joins(:workspace_users).where(workspace_users: { workspace_id: active_ws_ids }).distinct
    end

    # For restore action, don't filter by delta to allow loading both active and deleted contacts
    # validate_restore_eligibility will handle proper validation
    if action_name == 'restore'
      scope.where(helpdesk_agent: false, user_role: user_role).includes(:department_users, :avatar, :location, :departments, :tags, flexifield: :reporting_manager)
    elsif action_name == 'show' || (action_name == 'index' && params[:include_agents] == 'true')
      scope.where(user_role: user_role, delta: true).includes(:department_users, :avatar, :location, :departments, :tags, flexifield: :reporting_manager)
    else
      scope.where(helpdesk_agent: false, user_role: user_role, delta: true).includes(:department_users, :avatar, :location, :departments, :tags, flexifield: :reporting_manager)
    end
  end

  # for esm, return all users from the account. for msp, return all users from the current workspace
  def strategies_scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :associated_users, workspace: Workspace.current).call
  end

    def set_custom_errors(item = @item)
       ErrorHelper.rename_error_fields(ContactConstants::FIELD_MAPPINGS.merge(@name_mapping), item)
    end

    def error_options_mappings
      @name_mapping.merge(ContactConstants::FIELD_MAPPINGS)
    end

    def assign_protected
      params[cname][:deleted] = true if @item.email.present? && @item.email =~ ContactConstants::MAILER_DAEMON_REGEX
    end

    def valid_content_type?
      return true if super
      allowed_content_types = ContactConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
      allowed_content_types.include?(request.content_mime_type.ref)
    end

    def build_department_attributes
      [:department_head, :change_department_head].each { |key| params[cname][key] = false if unset_dept_assoc_tkt_or_chg_privilege?(key) }
      params[cname][:department_users_attributes] = { department_id: params[cname].delete(:department_ids).join(",")} if params[cname][:department_ids]
    end

    def build_workspace_users_attributes
      params[cname][:workspace_users_attributes] = { workspace_id: params[cname].delete(:belongs_to_workspace_ids).join(",")} if params[cname][:belongs_to_workspace_ids]
      params[cname][:tags] = Array(params[cname][:tags]).join(',') if params[cname].key?(:tags)
    end

    def unset_dept_assoc_tkt_or_chg_privilege?(key)
      return false unless params[cname].key?(:department_ids)
      # We can already have the view_all_tickets flag set for a set of department_ids in create
      # Switching this to false if it is not passed again, and a new set of departments are passed for update
      # This is done to ensure that the API is not mistakenly used to give the contact view_all_tickets permission for a department, she/he should not have access to
      param_departments = (params[cname][:department_ids] || []).uniq
      return true if !params[cname].key?(key) && action_name == 'update' && (param_departments - @item.department_ids).present?
      # to remove the dept_head priv for a user when all depts are being nullified for a user
      return true if params[cname][:department_ids].blank?
    end

    def build_user_emails_attributes
      email_attributes = []
      emails_to_be_destroyed = []
      primary_email = @email_objects[:primary_email]
      primary_email_changed = @item.email != primary_email
      is_update_and_fid_v2_api = update? && current_account.freshid_org_v2_enabled?
      existing_primary_id = @item&.primary_email&.id if is_update_and_fid_v2_api

      # old emails to be retained
      @email_objects[:old_email_objects].each do |user_email|
        # if user_emails contains the new primary_email we will have to remove it as the existing primary will get
        # overwritten and will give duplicate key error
        if primary_email_changed && user_email.email == primary_email
          emails_to_be_destroyed << user_email
          # We need to change the email of existing primary email to the new email which has to be primary so it will avoid the duplicate key error
          email_attributes << { 'email' => user_email.email, 'id' => existing_primary_id, 'primary_role' => true } if is_update_and_fid_v2_api
        # if primary_email is updated and existing primary is moved to user_emails create a new user_email to handle
        # existing primary_email being overwritten as part of set_primary_email callback
        elsif primary_email_changed && user_email.email == @item.email
          @email_objects[:new_emails] << user_email.email
        else
          email_attributes << { 'email' => user_email.email, 'id' => user_email.id, 'primary_role' => user_email.email == primary_email }
        end
      end

      # new emails to be added
      # for update user_email record with for updated primary_email isn't explicitly required as existing primary user_email is updated
      # to as part of callbacks
      @email_objects[:new_emails].each do |email|
        email_attributes << { 'email' => email, 'primary_role' => email == primary_email } if create? || (update? && email != primary_email)
        # We need to change the email of existing primary email to the new email which has to be primary so it will avoid the duplicate key error
        email_attributes << { 'email' => email, 'id' => existing_primary_id, 'primary_role' => true } if is_update_and_fid_v2_api && email == primary_email
      end

      # emails to be destroyed
      if update?
        emails_to_be_destroyed += (@item.user_emails - @email_objects[:old_email_objects])
        emails_to_be_destroyed.each do |user_email|
          email_attributes << { 'email' => user_email.email, 'id' => user_email.id, '_destroy' => true } unless primary_email_changed && user_email.email == @item.email
        end
      end

      Hash[(0...email_attributes.size).zip email_attributes]
    end

    def blueprint_view
      private_api? ? :api_v2_private : :api_v2
    end

    def set_children_users
      delete_or_block = false
      @children = current_account.all_contacts.not_in(@item).where({id: params["secondary_requesters"].to_s.split(',')})
      render_request_error :requester_not_present, 400 if @children.blank?
      @children.each { |contact| delete_or_block = delete_or_block | contact.deleted? | contact.blocked? }
      render_request_error :secondary_requester_should_be_active, 400 if delete_or_block
    end

    def validate_primary_user
      render_request_error :primary_requester_should_be_active, 400 if @item.blank? || @item.deleted? || @item.blocked?
    end

    def check_limits
      User::MERGE_VALIDATIONS.each do |att|
        render_request_error :email_limit, 400 if exceded_user_attribute(att[0], att[1])
      end
    end

    def validate_target_users_alias
      return unless Account.current&.login_with_alias?
      response = check_user_is_in_org(@children, @item.email)
      @item.errors.add(:user_exist_in_non_fs_account, message: :user_exists_in_another_non_fs_account, users_eml: response[:non_fs_user_emails].join(', '), code: :bad_request) unless response[:non_fs_user_emails].empty?
      @item.errors.add(:user_exist_as_agent, message: :user_exists_in_another_fs_account, users_eml: response[:agent_emails].join(', '), code: :bad_request) unless response[:agent_emails].empty?
      @item.errors.add(:deactivated_user, message: :user_exists_as_deactivated_state, users_eml: response[:deactivated_users].join(', '), code: :bad_request) unless response[:deactivated_users].empty?
      @item.errors.add(:parent_user_not_present, message: :source_user_not_exist_in_account, users_eml: @item.email, code: :bad_request) if response[:source_user_not_present]
      render_errors(@item.errors) if @item.errors.present?
    end
    def forget?
      current_action?('forget')
    end
    def exceded_user_attribute(att, max) # emails, 5
      [@item.send(att), @children.map { |x| x.send(att) }].flatten.compact.reject(&:empty?).length > max
    end

  def build_object
    # As we are building user object with params, excepting contact additional_permit_keys.
    expect_keys = [:department_ids, :image_avatar_data] | WorkspaceStrategies::Helpers::Contact.fetch('additional_permit_keys')
    @item = scoper.new(params_hash(params[cname].except(*expect_keys)))
  end

  def validate_for_move_workspace
    # permit_params is called in before_action during contact update action. but, we called update action from move_workspace action.
    # permit_params is skipped. hence manually added.
    permit_params
    target_workspace_id = params[:target_workspace_id]
    workspace = current_account.workspaces_from_cache_by_display_ids[target_workspace_id]
    @item.errors.add(:workspace, message: :invalid_workspace, code: :invalid_workspace) unless current_workspace.display_id.eql? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    @item.errors.add(:workspace, message: :target_workspace_inactive, code: :target_workspace_inactive) unless workspace&.active?
    @item.errors.add(:tickets, message: :contacts_with_tickets_reassign_not_allowed, code: :contacts_with_tickets_reassign_not_allowed) if @item.tickets.exists?
    render_errors(@item.errors) if @item.errors.present?
  end

    def render_blueprint(blueprint, data, options = {}, status = 200, location = nil)
      @json_response = blueprint.render(data, options)
      render '/json_response', status: status, location: location
    end
    wrap_parameters(*wrap_params)

  def initialize_search_parameters
    super
    @klasses = ['User']
    @search_context = :full_text_search
    @fallback	= true
    @no_render = true
  end

  def construct_es_params
    super.tap do |es_params|
      es_params[:sort_by]             = (params[:order_by].to_s.strip.presence || ContactConstants::DEFAULT_ORDER_BY).to_s
      es_params[:sort_direction]      = (params[:order_type].to_s.strip.presence || ContactConstants::DEFAULT_ORDER_TYPE).to_s
      es_params[:size]                = @size
      es_params[:from]                = @offset
      es_params[:freshquery] 					= construct_freshquery
    end
  end

  def construct_freshquery
    helpdesk_agent_query = Search::Fql.new("helpdesk_agent", 'false')
    base_query = Search::Fql.create_from_query("~@all: '#{params[:q]}'").f_and(helpdesk_agent_query)
    # Only add workspace filter if we have a specific workspace (not for belongs_to_workspace_id=0)
    if Workspace.current&.display_id.present?
      belongs_to_workspace_query = Search::Fql.new("belongs_to_workspace_ids", Workspace.current.display_id)
      base_query = base_query.f_and(belongs_to_workspace_query)
    end
    base_query.to_s
  end

  def esv2_contacts_models
    ApiSearchConstants::CONTACT_ASSOCIATIONS
  end

  # Override to handle belongs_to_workspace_id=0 case for privilege checking
  def validatable_workspace_id
    # When belongs_to_workspace_id=0 (get all contacts), use global workspace for privilege checking
    if params[:belongs_to_workspace_id].present? && params[:belongs_to_workspace_id].to_i == 0
      Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    else
      super
    end
  end

  # Check if the user is active, not blocked, and not deleted, it's handle in after_load_object
  def validate_convert_to_agent_for_msp
    # Check if the user belongs to workspace ID 3, If not, then render an error
    render_request_error(:convert_to_agent_invalid_client, 400) and return unless @item.belongs_to_workspace_ids.include?(Client::MSP_CLIENT_DISPLAY_ID)
  end

  def validate_reactivate_for_msp
    # if workspace is not active, then reactivate contact should not happen fail
    # Skip workspace validation when belongs_to_workspace_id=0 (all contacts mode)
    return if params[:belongs_to_workspace_id].present? && params[:belongs_to_workspace_id].to_i == 0
    render_request_error(:reactivate_contact_inactive_client, 400) and return unless Workspace.current&.active?
  end

  def validate_restore_eligibility
    # Contact must be deleted to be restored
    render_request_error(:contact_already_active, 400) and return unless @item.deleted?

    # Contact must not be blocked
    render_request_error(:contact_blocked, 400) and return if @item.blocked?

    # Merged contacts (parent_id != 0) cannot be restored
    render_request_error(:merged_contact_cannot_restore, 400) and return if @item.parent_id != 0
  end
end
