class ApiGroupsController < ApiApplicationController
  include StrongParams::Group
  before_action :set_current_workspace
  before_action :check_and_assign_workspace_id, only: [:create]
  before_action :check_and_assign_index_workspace_id, only: [:index]
  before_action :initialize_agents, :render_on_error, only: [:create, :update]
  skip_before_action :load_object, only: [:autocomplete, :all_groups, :workspace_groups]
  before_action :build_delete_rest_group_approval, only: [:destroy], if: -> { Account.current.secret_groups_enabled? }
  before_action :validate_workspace_id, only: [:autocomplete, :workspace_groups, :index]
  before_action :required_privilege_for_approval?, only: [:restricted_group_approval_remainder, :restricted_group_approval_cancel]
  skip_before_action :sanitize_params, only: [:update]
  before_action :sanitize_params_update, only: [:update]
  DEPRECATED_ATTRIBUTES = [:agent_ids].freeze

  def index
    super
    render_blueprint(@items, :groups)
  end

  def show
    super
    render_blueprint(@item, :group)
  end

  def create
    build_agent_groups_attributes
    if @item.save
      status = @approved_created ? 202 : 201
      render_blueprint(@item, :group, status,  send("api_group_url", @item.id))
    else
      render_custom_errors(@item)
    end
  end

  def update
    build_agent_groups_attributes
    build_disable_approval if Account.current.secret_groups_enabled?
    if @item.update(params[cname])
      status = @approved_created ? 202 : 200
      render_blueprint(@item, :group, status)
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    if @approval_module_hash
      @item.approval_module_mappings_attributes = @approval_module_hash
      return render_blueprint(@item, :group, 202) if @item.save
    else
      return head 204 if @item.destroy
    end
    render_custom_errors
  end

  def agents
    agents = @item.agents.select([:id,:name, :last_name]).sort_by{|obj| obj.name.downcase}
    @json_response = agents.map {|agent| {id: agent.id, name: agent.name}}.to_json
    render "/json_response"
  end

  def autocomplete
    groups = params[:workspace_id].present? ? current_account.groups.exclude_archived_ws.where("name like ? and workspace_id = ?" , "%#{params[:q]}%", "#{params[:workspace_id]}".to_i) : current_account.groups.exclude_archived_ws.where("name like ?", "%#{params[:q]}%")
    results = groups.present? ? groups.pluck(:id, :name).each_with_object([]) do |arr, res|
      res.push({ id: arr[0], value: CGI.unescapeHTML(arr[1]) })
    end : []
    @response_data = { groups: paginate_items(results) }
    render "/response"
  end

  def notify_msteam_association
    @response_data = { }
    params[nscname][:channel] = "msteams".freeze
    @item.channel_association_callback(params[nscname])
    @response_data[:notified] = true
    render "/response"
  end

  def all_groups
    @items = scoper.sort_by { |obj| obj.name.downcase }
    @items = paginate_items(@items) if params[:per_page] || params[:page]
    render_blueprint(@items, :groups)
  end

  def agents_with_details
    agents = @item.agents
    @response_data = { agents: UserBlueprint.render_as_hash(agents, view: :oncall_schedule) }
    render "/response"
  end

  def restricted_group_approval_remainder
    @response_data = { }
    approval_mapping = @item.approval_module_mappings.find(params[nscname][:approval_mapping_id])
    approval_mapping.resend_approval
    @response_data[:reminder_sent] = true
    render "/response"
  end

  def restricted_group_approval_cancel
    approval_mapping = @item.approval_module_mappings.find(params[nscname][:approval_mapping_id])
    approval_mapping.cancel
    render '/response'
  end

  def workspace_groups
    items = Workspace.current_workspace(params[:workspace_id]).groups_from_cache
    render_view(GroupBlueprint, items, 200, { view: :group_list, root: :groups})
  end

  private
    def render_on_error
      @delegator_params.merge!({final_leaders: @final_leaders, final_agent_list: @final_agent_list, existing_leaders: @existing_leaders, final_members: @final_members, final_observers: @final_observers })
      grp_del = GroupDelegator.new(@delegator_params, @item, action)
      render_custom_errors(grp_del, true) if grp_del.invalid?
    end

    def permit_cname
      :api_group
    end

    def permit_params
      fields = accessible_permit_keys
      fields |= ['created_at'] if create? && partner_migration?
      params[permit_cname] = params[permit_cname].permit(*fields)
    end

    def validate_filter_params(additional_fields = [:filter])
      if private_api?
        additional_fields = [:filter, :ids]
        super(additional_fields)
      else
        additional_fields = [:filter, :workspace_id, :ids]
        super(additional_fields)
      end
    end

    def validate_params
      track_deprecated_attribute if  deprecated_attributes?
      params[cname].permit(*(group_params))
      ParamsHelper.assign_and_clean_params({ unassigned_for: :assign_time, auto_ticket_assign: :ticket_assign_type, business_hours_id: :business_calendar_id},
                                           params[cname])
      group = ApiGroupValidation.new(params[cname], @item)
      render_custom_errors group, true unless group.valid?
      @delegator_params = params[cname].slice(:agent_ids, :members, :observers, :escalate_to, :business_calendar_id, :leaders, :restricted, :approval_required, :workspace_id)
      @leaders = params[permit_cname].delete(:leaders)
      @observers = params[permit_cname].delete(:observers)
      @agent_ids = params[permit_cname].delete(:agent_ids)
      @members = params[permit_cname].delete(:members) || @agent_ids
    end

    # overridden in api/app/controllers/channel/internal/groups_controller.rb
    def group_params
      group_params = (Account.current.features_included?(:round_robin) ? GroupConstants::FIELDS : GroupConstants::FIELDS_WITHOUT_TICKET_ASSIGN).dup
      group_params.push(:workspace_id)
      group_params.push(:agent_ids) if !Account.current.block_agent_deprecated_attrs? || private_api?
      # Restricted Group feature not available in non-primary workspaces
      # In case of new record, if no workspace id present, primary workspace get considered
      if !Account.current.restricted_groups_in_secondary_workspaces?
        is_primary_workspace = params[cname][:workspace_id].present? ? Workspace.find_by(display_id: params[cname][:workspace_id])&.primary : (@item.present? ? @item.workspace.primary : true)
        group_params -= %w(restricted leaders approval_required) unless is_primary_workspace
      end
      group_params.push(:created_at) if create? && partner_migration?
      group_params
    end

    def load_object
      @item = if show?
        scoper.find(params[:id].to_i) rescue nil
      else
        scoper.detect { |group| group.id == params[:id].to_i }
      end
      log_and_render_404 unless @item
    end

    def scoper
      custom_scope_param = (allowed_filter_scopes & [params[:filter].to_sym]).first if params[:filter].present?
      return current_account.groups.send(custom_scope_param).order(:name) if custom_scope_param.present?
      if @privilege_workspace.present?
        current_account.groups.where(workspace_id: @privilege_workspace)
      else
        (create? || show?) ? current_account.groups : current_account.groups_from_cache
      end
    end

    def allowed_filter_scopes
      [:my_agent_groups]
    end

    def initialize_agents
      prepare_array_fields(%w[agent_ids members observers] & params[cname].keys)
      observer_groups, member_groups = @item.agent_groups.partition(&:observer)
      @final_members = @members ? @members : member_groups.map(&:user_id)
      @existing_leaders = @item.leaders.map(&:id)
      @final_observers = @observers ? @observers : observer_groups.map(&:user_id)
      @final_leaders =  @leaders ? @leaders : @existing_leaders
      @final_agent_list = (@final_members + @final_observers).uniq
    end

    def load_objects
      if params[:ids].present?
        items = current_account.groups.includes(:agent_groups, :approval_module_mappings).order(:name)
        items = items.where(id: params[:ids].split(',').map(&:to_i))
        super(items)
      else
        base_items = scoper
        items = base_items.is_a?(Array) ? base_items : base_items.includes(:agent_groups, :approval_module_mappings).order(:name)
        super(items)
      end
    end

    def sanitize_params
      params[cname][:assign_time] = GroupConstants::UNASSIGNED_FOR_MAP[params[cname][:assign_time]]
    end
    def sanitize_params_update
      current_assign_time = params[cname][:assign_time]
      existing_assign_time = Group.find_by(id: params[:id]).assign_time
      if existing_assign_time.nil? && current_assign_time.nil?
        # Setting default value of assign_time.
        params[cname][:assign_time] = 1800
      elsif current_assign_time.present?
        params[cname][:assign_time] = GroupConstants::UNASSIGNED_FOR_MAP[current_assign_time]
      end
    end

    # rubocop:disable Metrics/PerceivedComplexity
    def build_agent_groups_attributes
      return unless @members || @observers || @leaders
      agent_list_hash = []
      @approval_module_hash = []
      @existing_agent_groups = @item.present? ? @item.agent_groups.index_by(&:user_id) : {}
      unless @item.approval_required || params[cname][:approval_required]
        agent_list_hash += build_agent_list_hash(@final_agent_list, @final_members, @final_observers, @final_leaders)
      else
        pending_approvals = @item.approval_module_mappings.agent_actions.requested.index_by(&:actionable_data)
        new_agent_groups = @final_agent_list - @existing_agent_groups.keys - pending_approvals.keys
        new_leaders = @final_leaders - @existing_leaders - pending_approvals.keys
        leader_addition = new_agent_groups & new_leaders
        new_agent_groups -= leader_addition
        leader_conversion = new_leaders - leader_addition
        old_leaders = @final_leaders - new_leaders - pending_approvals.keys
        new_observers = new_agent_groups & @final_observers
        new_members = new_agent_groups - new_observers
        observer_leader_addition = leader_addition & @final_observers
        member_leader_addition = leader_addition - observer_leader_addition
        @approval_module_hash += build_approval_mapping_hash(new_members, :member_addition)
        @approval_module_hash += build_approval_mapping_hash(new_observers, :observer_addition)
        if !@item.new_record? && @item.approval_required
          @approval_module_hash += build_approval_mapping_hash(member_leader_addition, :member_leader_addition)
          @approval_module_hash += build_approval_mapping_hash(observer_leader_addition, :observer_leader_addition)
          @approval_module_hash += build_approval_mapping_hash(leader_conversion, :grant_leader_permission)
        end
        final_leaders = (@item.new_record? || !@item.approval_required) ? @final_leaders : old_leaders
        final_agent_list = @existing_agent_groups.slice(*@final_agent_list).keys | final_leaders
        agent_list_hash += build_agent_list_hash(final_agent_list, @final_members, @final_observers, final_leaders)
        @approval_module_hash += set_approval_cancellation(pending_approvals.values)
      end
      @existing_agent_groups.except(*@final_agent_list).values.each do |agent_group|
        agent_list_hash << { id: agent_group.id, _destroy: 1}
      end
      @item.agent_groups_attributes = agent_list_hash
      @item.approval_module_mappings_attributes = @approval_module_hash
      params[cname].reject! { |k| %w(members observers leaders agent_ids).freeze.include?(k) }
    end
    # rubocop:enable Metrics/PerceivedComplexity

    def build_disable_approval
      return unless @item.restricted && @item.approval_required
        params[cname][:approval_module_mappings_attributes] ||= []
      if params[cname].key?(:restricted) && !params[cname][:restricted]
        @approval_module_hash = build_group_approval_mapping_hash(:disable_restriction)
        params[cname][:approval_module_mappings_attributes] += @approval_module_hash
        params[nscname].extract!(:restricted, :approval_required)
      elsif params[cname].key?(:approval_required) && !params[cname][:approval_required]
        @approval_module_hash = build_group_approval_mapping_hash(:disable_approval)
        params[cname][:approval_module_mappings_attributes] += @approval_module_hash
        params[nscname].extract!(:approval_required)
      end
    end

    def build_delete_rest_group_approval
      return unless @item.restricted && @item.approval_required
      unless @item.admin_approvals_pending?
        @approval_module_hash = build_group_approval_mapping_hash(:delete_restricted_group)
      else
        if @item.awaiting_disable_restriction_approval.present?
          @item.errors.add(:destroy, :cannot_destroy_disable_restriction_approval_is_pending)
        elsif @item.awaiting_disable_add_agent_approval.present?
          @item.errors.add(:destroy, :cannot_destroy_disable_add_agent_approval_is_pending)
        elsif @item.awaiting_delete_restricted_group_approval.present?
          @item.errors.add(:destroy, :cannot_destroy_delete_approval_is_pending)
        end
        render_custom_errors @item, false
      end
    end

    def set_custom_errors(item = @item)
      ErrorHelper.rename_error_fields(GroupConstants::FIELD_MAPPINGS, item)
    end

    def error_options_mappings
      GroupConstants::FIELD_MAPPINGS
    end

    def render_blueprint(item, root, status = 200, location = nil)
      @json_response = GroupBlueprint.render(item, view: :api_v2, root: root)
      render "/json_response", status: status, location: location
    end

    def build_approval_mapping_hash(user_ids = [], actionable_method)
      approval_hash = []
      return approval_hash if user_ids.blank?
      @approved_created = true
      user_ids.each do |user_id|
        approval_hash << {
          actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[actionable_method],
          approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
          actionable_data: user_id
        }
      end
      approval_hash
    end

    def build_group_approval_mapping_hash(actionable_method)
      @approved_created = true
      [{
           actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[actionable_method],
           approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]
       }]
    end

    def build_agent_list_hash(user_ids = [], member_list = [], observer_list = [], leader_list = [])
      agents_hash = []
      consider_observer_list = ( @observers ? true : false )
      user_ids.each do |user_id|
        agents_hash << {
          id: @existing_agent_groups[user_id].try(:id),
          user_id: user_id,
          observer: current_account.agent_assignability_enabled? && (consider_observer_list ? observer_list.include?(user_id) : !member_list.include?(user_id)),
          leader: current_account.secret_groups_enabled? && leader_list.include?(user_id)
        }
      end
      agents_hash
    end

    def set_approval_cancellation(approval_module_mappings)
      approval_hash = []
      pending_leaders_removed = @leaders ? approval_module_mappings.select(&:grant_leader?).map(&:actionable_data) - @leaders : []
      pending_member_removed = @members ? approval_module_mappings.map(&:actionable_data) - @members : []
      pending_observer_removed = @observers ? approval_module_mappings.map(&:actionable_data) - @observers : []
      pending_agent_removed = (pending_member_removed + pending_observer_removed).uniq
      approval_module_mappings.each do |approval_mapping|
        if((pending_agent_removed.include?(approval_mapping.actionable_data)) ||
           (pending_leaders_removed.include?(approval_mapping.actionable_data)))
          approval_hash << { id: approval_mapping.id, approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled]}
        end
      end
      approval_hash
    end

  def validate_workspace_id
    return if params[:workspace_id].blank?
    result = current_account.workspaces_from_cache_by_display_ids.key?(params[:workspace_id].to_i)
    render_errors({ workspace_id: :invalid_id}, {id: params[:workspace_id].to_i}) unless result
  end

  def required_privilege_for_approval?
    return access_denied unless current_user.user_workspace_ids(:manage_agents).include?(@item.workspace_id) || current_user.user_workspace_ids(:admin_tasks).include?(@item.workspace_id)
  end

  def check_and_assign_workspace_id
    @item.workspace_id = params[cname][:workspace_id] = WorkspaceStrategies::Helpers::AgentGroup.fetch('default_workspace_id') if @item.workspace_id.blank?
  end

  def check_and_assign_index_workspace_id
    @privilege_workspace = params[:workspace_id] = params[:workspace_id].nil? ? WorkspaceStrategies::Helpers::AgentGroup.fetch('default_workspace_id') : params[:workspace_id].to_i
  end

  def user_have_manage_user_in_all_workspace?(all_workspace_id, privileged_workspace_id)
    (all_workspace_id - privileged_workspace_id).blank?
  end

  # update workspace_id, if not received
  def set_current_workspace
    return if params.dig(cname, :workspace_id).present?

    # If action is create or index, when account is in MSP mode, default workspace will be global workspace. Otherwise, default workspace will be primary workspace.
    # In case of update, show and destroy, workspace will be fetched from group object.
    workspace = (create? || index?) ? default_workspace : (update? || show? || destroy?) ? current_account.groups.find_by(id: params[:id]).workspace : nil
    return if workspace.blank?

    workspace.make_current
    cookies['current_workspace_id'] = { value: workspace.display_id, http_only: true }
  end

  def default_workspace
    current_account.workspaces.find_by(display_id: WorkspaceStrategies::Helpers::AgentGroup.fetch('default_workspace_id'))
  end

  def check_privilege
    return if bypass_permission?
    super
  end

  def allowed_to_access?
    super
  end

  def deprecated_attributes?
   current_account.track_user_deprecated_attr? && DEPRECATED_ATTRIBUTES.any? { |k| params[cname].key?(k) }
  end

  def track_deprecated_attribute
    dep_attrs = DEPRECATED_ATTRIBUTES.map(&:to_s)
    Rails.logger.info "TRACK_DEPREACTED_ATTRIBUTE_USAGE: AgentGroup Account #{Account.current.id} #{params[cname].keys & dep_attrs}"
  end

  def bypass_permission?
    return @bypass_permission if defined?(@bypass_permission)
    @bypass_permission = (action_name == 'index' && is_native_mobile?)
  end
end
