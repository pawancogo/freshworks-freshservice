class User
	module ItilUser
		 extend ActiveSupport::Concern
	USER_TYPES = [ [ :system_user, "System", 1 ], [ :guest_user, "Guest", 2] ]
	USER_TYPE_NAME  = Hash[USER_TYPES.map {|i| [ i[0],i[1] ] }]
	USER_TYPE_CODE  = Hash[USER_TYPES.map {|i| [ i[0],i[2] ] }]
	FID_NAME_ESCAPE_REGEX = %r{[.<>&=();%":/]}


	included do
	extend ParserUtil 
	# Use alias_attribute to map last_name to string_uc02 column for ActiveRecord queries
	# Custom setter will override the automatic one below
	alias_attribute :last_name, :string_uc02
	before_create :delete_if_limit_reached, if: :requester_for_free_plan?
	before_update :delete_if_limit_reached, if: :update_requester_for_free_plan?
	before_update :check_for_department_head_privilege, if: :privileges_adv_changed?
	
	after_update :destroy_user_departments, :destroy_user_cabs, :cancel_approvals, if: :deleted?
  after_update :cancel_pending_rest_group_approvals, if: -> { deleted? && Account.current.features_included?(:secret_groups) }

	after_create :change_requester_limit_key, if: :requester_for_free_plan?
	after_update :change_requester_limit_key, if: :after_update_requester_for_free_plan?
	
  validates_presence_of :name, if: :no_email?

	scope :fetch_users, lambda {|users| where(id: users) }
	
	scope :name_only, -> {
			select("users.id", "coalesce(concat(users.name,' ',users.#{User.last_name}), users.name) as name")
		}

	after_commit :destroy_requester_groups, :remove_reporting_manager, on: :update

	before_validation :set_user_role, unless: -> { system_user? || guest_user? }, on: :create

	xss_sanitize only: [:name,:email,:language, :job_title, :string_uc02,:description,:phone,:mobile,:address], plain_sanitizer: [:name,:email,:language, :job_title, :string_uc02,:description,:phone,:mobile,:address]
  delegate :admin, to: :ad_user, prefix: :ad, allow_nil: true

  # Override the setter created by alias_attribute with our custom implementation
	# This ensures source_location points to this file, not ActiveModel
	def last_name=(val)
		@old_last_name = self.last_name
		self[User.last_name] = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(decode_unicode_escape_sequences(val)).try(:gsub, '&amp;', '&'))
	end
	end

	class_methods do
		def get_user_with_email(email, skip_user_creation = false, workspace_id = nil)
			return if email.blank?
			parsed_email = parse_email_text(email)
			user = UserEmail.user_for_email(parsed_email[:email])
			unless user
				return Account.current.users.build({ email: parsed_email[:email], name: parsed_email[:name], helpdesk_agent: false, active: false }) if skip_user_creation
				create_params = {
					email: parsed_email[:email],
					name: parsed_email[:name],
					helpdesk_agent: false,
					active: false
				}
				create_params[:workspace_users_attributes] = { workspace_id: workspace_id.to_s } if workspace_id && ::WorkspaceStrategies::Helpers::Ticket.fetch(:assign_user_to_workspace?)
				user_sobj = UserCreateService.new({user_params: create_params, portal: Account.current.main_portal_from_cache})
				user_sobj.call
				user = user_sobj.user
			end
			user if user.id
		end

		def find_by_name(val)
			where(["coalesce(concat(name,' ',string_uc02), name) = ?",val]).first
		end

		def last_name
			:string_uc02
		end

		def extn
			:string_uc03
		end

    def parent_id
      :string_uc04
    end

    def freshid_user_id
      :string_uc05
    end

		def unique_job_titles account=::Account.current
			ActiveRecord::Base.connection.select_values("select DISTINCT(job_title) from users where account_id = #{account.id} and job_title is not NULL and TRIM(job_title) != ''")
		end
	end

	def agent_license_type
		::Agent.license_types[agent.license_type] if agent.present?
	end

	def requester_group_ids
		requester_group_mappings.pluck(:group_id)
	end
	alias_method :wf_requester_groups, :requester_group_ids

	# returns only agent_groups excluding cab groups of the agent
	def agent_group_ids
		groups.pluck(:group_id)
	end

	JOURNEY_SERVICE_PRIVILEGES = YAML.load_file(Rails.root.join('config/journey_service_privileges.yml')).freeze

	def jrny_admin_privileges
		JOURNEY_SERVICE_PRIVILEGES.inject(0) do |sum, (privilege, mask)|
			privilege?(privilege, nil, options: {}) ? sum + (2**mask) : sum
		end.to_s
	end

	def jrny_workspace_privileges(for_jwt = true)
  	privileges_list = ::Itil::RolesConstants::JOURNEY_REQ_OWNER_PRIVILEGES
		jrny_privs = scoped_abilities.transform_values { |scp_hash| scp_hash.transform_values { |privs| privs & privileges_list } }
		return [] if jrny_privs.blank?

		workspace_privileges = jrny_privs.map do |ws_id, scopes|
			scps = build_scope_hashes_and_grps(ws_id, scopes)
			ob_group_ids, mem_group_ids =
			for_jwt ?
				fetch_groups_for_jrny_priv(privileges_list, ws_id, scps) :
				agent_groups.where(workspace_id: ws_id).partition(&:observer).map { |groups| groups.map(&:group_id) }

		  {
		    ws_id: ws_id,
		    scps: scps,
		    mem_grp_ids: mem_group_ids,
		    obs_grp_ids: ob_group_ids
		  }
		end
	  workspace_privileges
	end

	def fetch_groups_for_jrny_priv(privileges_list, ws_id, scps)
		member_group_ids = agent_groups.where(observer: 0).pluck(:group_id).to_set
		group_ids = privileges_list.flat_map { |priv| privileged_groups(priv, nil, ws_id) || [] }.uniq
  	mem_group_ids = scps.blank? ? [] : group_ids.select { |gid| member_group_ids.include?(gid) }
  	ob_group_ids = scps.blank? ? [] : group_ids - mem_group_ids
  	[ob_group_ids, mem_group_ids]
	end

	def build_scope_hashes_and_grps(ws_id, scopes)
		scopes.filter_map do |scp_id, priv_syms|
		  next nil if priv_syms.blank?

		  scp_hash = { id: scp_id, prv: priv_syms.map(&:to_s) }
	    add_privilege_groups_if_applicable(scp_hash, ws_id) if scp_id.eql?(::User::SCOPE_MAPPING_TOKEN_BY_KEY[:spec_g]) # Special handling for spec_g
		  scp_hash
		end
	end

	def add_privilege_groups_if_applicable(scp_hash, ws_id)
	  {vw_grp: :view_journey_requests, ed_grp: :edit_journey_requests, cnl_grp: :cancel_journey_requests, del_grp: :delete_journey_requests
	  }.each do |key, prv|
	    grp = privilege_groups_from_cache_esm.dig(prv, ws_id)
	    scp_hash[key.to_s] = grp if grp && grp.any?
	  end
	end

	def onboarding_user?
		return false unless account.employee_onboarding_enabled?
		return true if admin_tasks
		if agent?  
			(agent_groups.pluck(:group_id) & account.employee_onboarding_groups['agent']).present?
		else
			(requester_groups.pluck(:id) & account.employee_onboarding_groups['requester']).present?
		end
	end

  def offboarding_user?
  	return false unless account.features_included?(:offboarding)
    return true if admin_tasks
    agent? ? (agent_groups.pluck(:group_id) & (account.employee_offboarding_groups&.dig('agent') || [])).present? :
      (requester_groups.ids & (account.employee_offboarding_groups&.dig('requester') || [])).present?
  end

	def user_allowed_req_groups?
        portal_group_ids = portal_config_additional_settings
        return false unless portal_group_ids.present?
        requester_group_ids = self.requester_group_mappings.pluck(:group_id)
        requester_group_ids.present? && !(requester_group_ids & portal_group_ids.map(&:to_i)).empty?
	end

	def account_additional_settings
		account.account_additional_settings_from_cache
	end

	def portal_config_additional_settings
		return account_additional_settings.additional_settings[:change_request_group_ids] unless account.mee_multiple_portals_erm?
		portal = Portal.current || account.main_portal_from_cache
		portal.change_request_group_ids || account_additional_settings.additional_settings[:change_request_group_ids]
	end

	def set_user_role
		self.user_role = nil
	end

	def department_users_attributes=(dep_attributes)
	  	changed_depts = dep_attributes[:department_id].to_s.split(',')
	  	department_users.find_each {|du| du.destroy unless changed_depts.include?(du.department_id.to_s)} unless dep_attributes.has_key?(:build_only)

	  	account_dept_ids = self.account.department_ids
	  	changed_depts.each do |dep_id|
	  		if !department_users.map(&:department_id).include?(dep_id.to_i) && account_dept_ids.include?(dep_id.to_i)
					dep_attributes.key?(:create_department_users) ? department_users.create({department_id: dep_id, skip_user_push_to_central: new_record?}) : department_users.build({department_id: dep_id, skip_user_push_to_central: new_record?})
	  		end
	  	end
	end

	def user_basic_info
		if self.user_emails.present?
	      self.user_emails.map{|x| {:id => id, :name => name, :email => x.email, :phone => phone, :mobile => mobile}}
	    else
	      [{:id => id, :name => name, :email => email, :phone => phone, :mobile => mobile}]
	    end
	end

	def check_approval_cancel_privileges
		self.privilege?(:admin_tasks) || self.privilege?(:delete_changes)
	end

	def location_name
		self.location.try(:name)
	end

	def ad_user_attributes=(ad_user_attributes)
	  	if self.ad_user
	  		ad_user.update(ad_user_attributes)
	  	else
	  		build_ad_user(ad_user_attributes)
	  	end
	end

	def name
		read_attribute(User.last_name).blank? ? super : "#{super} #{read_attribute(User.last_name)}"
	end

	def first_name=(val)
    @old_first_name ||= name.to_s.gsub(last_name.to_s, "").strip
		self[:name] = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(decode_unicode_escape_sequences(val)).try(:gsub, '&amp;', '&'))
	end
	
	def has_items_import_privilege?
		(
			privilege?(:manage_ci, options:{check_for_any_workspace: true})
		) && privilege?(:manage_configuration_settings)
	end

	def manage_locations_privilege?
		privilege?(:manage_locations)
	end

	def remove_force_authn_redis_key(session_id)
		key = Redis::RedisKeys.multi_key(:agent_force_auth, id, session_id)
		BaseRedis.remove_key(key)
	end

	def check_force_authn_redis_key(session_id)
		key = Redis::RedisKeys.multi_key(:agent_force_auth, id, session_id)
		BaseRedis.get_key(key)
	end

	def requester_for_free_plan?
		@requester_for_free_plan ||= (!helpdesk_agent? && account.itil_free_plan?)
	end

	def update_requester_for_free_plan?
		@update_requester_for_free_plan ||= ((helpdesk_agent_changed? || deleted_changed?) && account.itil_free_plan?)
	end

	def requester_limit_reached?(is_itil_free, limit)
		is_itil_free && !helpdesk_agent? && account.contacts.count >= limit
	end

	def after_update_requester_for_free_plan?
		((saved_change_to_helpdesk_agent? || saved_change_to_deleted?) && account.itil_free_plan?)
	end

	def domain_name
		ad_user.itil_domain.name if ad_user && ad_user.itil_domain
	end

	def change_department_head
		privilege?(:change_department_head, nil, options: { account_level_access: true } )
	end
	alias_method :view_department_changes_in_portal?, :change_department_head

	def change_department_head=(checked)
		val = checked.to_s.to_bool
		return if change_department_head == val
		@change_department_head = val
	end

	def department_head=(checked)
		val = checked.to_s.to_bool
		return if department_head == val || deleted?
		@department_head = val
	end

	def set_department_head_privilege
		return if department_head?
		self.department_head = true
		save
	end

	def remove_department_head_privilege
		return unless department_head? && departments_as_head.blank?
		self.department_head = false
		save
	end

  	def departments_as_head
  		@head_departments ||= departments.where(["itil_departments.head_id = ? or itil_departments.prime_user_id = ? ", self.id, self.id])
  	end

  	def department_head?
			::WorkspaceStrategies::Helpers::User.fetch('privilege?', :department_head, self, ::Workspace.current.try(:display_id))
  	end
  	alias_method :department_head, :department_head?

	def ticket_workspace_head?
		privilege?(:ticket_workspace_head, nil, options: { workspace_id: ::Workspace.current.try(:display_id) } )
	end

	alias_method :ticket_workspace_head, :ticket_workspace_head?

	def ticket_workspace_head=(checked)
		return unless [true, false].include?(checked)
		return if ticket_workspace_head == (val = checked.to_s.to_bool)

		self.ticket_workspace_head_ids = val ? [::Workspace.current.display_id] : []
	end

	def ticket_workspace_head_ids
		@ticket_workspace_head_ids ||= privileged_workspace_from_cache[:ticket_workspace_head] || []
	end

	def ticket_workspace_head_ids=(ids)
		return unless ids.is_a?(Array) && ids.all?(Integer)

		ids ||= []
		@ticket_ws_head_ids_changed = ids != ticket_workspace_head_ids
		@ticket_workspace_head_ids = ids
	end

	def workspace_ids # ESM:todo need to change this
		privileged_workspace_from_cache.values.flatten.uniq
	end

	def agent_permissible_workspace_ids
		WorkspaceStrategies::Helpers::User.fetch(:permissible_workspace_ids, self, true)
	end

  	def department_names
	   	self.departments.try(:map,&:name)
	end
	alias_method :company_names, :department_names

  	def department_names_csv
  		department_names.join(", ")
  	end
	
  	def department
  		department_users
  	end

  	def system_user?
  		self.user_role == USER_TYPE_CODE[:system_user]
  	end

  	def ai_agent?
  		return false unless user_role == USER_TYPE_CODE[:system_user]
  		return false unless agent&.ai_agent?
  		true
  	end

  	def guest_user?
  		user_role == USER_TYPE_CODE[:guest_user]
  	end

  	def is_not_verified?
  		!self.active? && self.has_email? && !self.spam? && !self.blocked? && !self.system_user?
  	end

  	def alive?
  		!(self.deleted || self.blocked || self.spam?)
  	end

  	def is_admin?
			return false unless Workspace.current.nil? ? user_workspaces(:view_admin).present? : privilege?(:view_admin)

			(::Helpdesk::Roles::ADMIN_PRIVILEGES - [:view_roles, :view_agents]).any? do |privilege|
				Workspace.current.nil? ? user_workspaces(privilege).present? : privilege?(privilege)
			end
  	end

  def is_account_admin?
    privilege?(:manage_account)
  end

  	def all_users_from_respective_departments
		self.departments.includes(:users).select("itil_departments.id").inject([]) {|res, dept| res << dept.users; res.flatten!}.uniq.collect! {|a| [a.email, a.email]}
	end

	def get_portal
		department_ids = self.departments.map(&:id)
    account.portals.exclude_main_portal.where(department_id: department_ids).order(:name).first
	end


  	def is_reporting_manager?
    	# checks if the current user is a reporting manager to any other user
    	::ContactFieldData.exists?(:long_uc01 => self.id,:account_id => self.account_id)
  	end

		def can_view_ci
			cmdb_permission_info(:view_ci)
		end

  	def can_manage_ci
  		cmdb_permission_info(:manage_ci)
  	end
  
  	def can_delete_ci
  		cmdb_permission_info(:delete_ci)
  	end

    def ticket_visibility_condition(db=:mysql)
     if db == :mysql
        case self.agent.find_ticket_scope
        when :all_tickets
          visibility_scope = []
        when :group_tickets
          visibility_scope = ["helpdesk_tickets.group_id in (?) OR helpdesk_tickets.responder_id = ?",
           privileged_groups(:manage_tickets).insert(0, 0), id]
        when :assigned_tickets
          visibility_scope = ["helpdesk_tickets.responder_id = ?", self.id]
        end
      elsif db == :redshift
        case self.agent.find_ticket_scope
        when :all_tickets
          visibility_scope = []
        when :group_tickets
          visibility_scope = ["report_table.group_id in (?) OR report_table.responder_id=?",
           privileged_groups(:manage_tickets).insert(0, 0), id]
        when :assigned_tickets
          visibility_scope = ["report_table.responder_id=?", self.id]
        end
      elsif db == :survey_mysql
        case self.agent.find_ticket_scope
        when :all_tickets
          visibility_scope = []
        when :group_tickets
          visibility_scope = ["survey_results.group_id in (?) OR survey_results.agent_id = ?",
           privileged_groups(:manage_tickets).insert(0, 0), id]
        when :assigned_tickets
          visibility_scope = ["survey_results.agent_id = ?", self.id]
        end
      end
      visibility_scope.present? ? "(#{self.class.send(:sanitize_sql_for_conditions,visibility_scope)})" : ""
    end

	def name_with_suffix
	  is_current_user? ? "#{name} (#{I18n.t('helpdesk.tickets.add_watcher.me')})" : name
	end

    # method added for activity fetching performance enhancement
    # https://fsbugs.freshservice.com/helpdesk/tickets/11001
    def get_assigned_ticket_count
		return -1 unless self.agent?
		@tickets_count ||= self.agent.tickets.count
    end

	::CommonConstants::ITIL_MODULES.each do |mod|
		define_method("has_#{mod}_permission?") do |item|
			priv = ::CommonConstants::VIEW_PRIVILEGE_MAPPING[mod]
			privilege?(priv, item)
		end
  end

		# rubocop:disable Cop/CopDisableFinder
		# rubocop:disable Metrics/CyclomaticComplexity
		# rubocop:disable Metrics/PerceivedComplexity
	def filter_req_gp_events
		return if system_user? || agent?
		[:location_id, :time_zone, :language, :job_title, :vip_user].each do |field|
			next unless @model_changes.include?(field)
			process_group_filter(:remove_and_add) and return if @model_changes.exclude?(:created_at)
			process_group_filter(:add) and return if send(field).present?
		end
		if @model_changes.include?(:deleted)
			action = deleted? ? :remove : :add
			process_group_filter(action) and return
		end
		process_group_filter(:add) and return if @model_changes.include?(:helpdesk_agent)
		# Email changed is added after deleted to handle user forget case.
		return unless @model_changes.include?(:email_changed)
		action = transaction_include_any_action?([:create]) ? :add : :remove_and_add
		process_group_filter(action)
	end
		# rubocop:enable Metrics/CyclomaticComplexity
		# rubocop:enable Metrics/PerceivedComplexity
		# rubocop:enable Cop/CopDisableFinder

 # this method is duplicated here. Actual set_contact_name is defined in user/callbacks.rb
	def set_contact_name # using self[:name] bcoz self.name will combine first_name & last_name . If first_name is nil then db throws error
		if self.first_name.blank? && email_obtained.present?
	      self.first_name = (email_obtained.split("@")[0]).capitalize
	    end
	end

	def copilot_sidebar_enabled_for_addon?
		return co_pilot_user? && account.copilot_sidebar_enabled?
	end

	def copilot_sidebar_enabled_for_exception?
		return agent? && account.freddy_copilot_exception? && account.copilot_sidebar_enabled?
	end

  	private

 			def is_current_user?
					User.current && User.current.id == id
			end

      def get_user_relation_options
				{
					exec_method_name: { push_to_central_v2: nil },
					exec_method_relation: 'user',
					exec_method_class: User,
					select: ['contact_field_data.id, contact_field_data.user_id']
				}
			end

  		def decode_unicode_escape_sequences(val)
				return val unless val && deleted?
				val.gsub(FID_NAME_ESCAPE_REGEX, '')
			end

  		def remove_reporting_manager
				return unless (deleted? or blocked?) && (parent.nil?)
				::ContactFieldData.update_all_in_batches({ long_uc01: nil }, { account_id: account_id, long_uc01: id }, get_user_relation_options) if is_reporting_manager?
			end

	  	def no_email?
			self.email.blank?
		end

  		def delete_if_limit_reached
  			requesters_count, @requesters_limit = account.contacts.count, account.requester_limit.to_i
  			self.deleted = true if (@requesters_limit <= requesters_count) && !helpdesk_agent?
  		end

      def cmdb_permission_info(privilege)
        if @esm_v2_endpoint
          return [] unless account.ham_enabled?
          user_workspaces(privilege).map(&:display_id)
        else
          return false unless account.ham_enabled?
          primary_workspace_id = account.workspaces.primary_workspace&.display_id
          privilege?(privilege, nil, options: { workspace_id: primary_workspace_id })
        end
      end

		def change_requester_limit_key
			requesters_count = account.contacts.count
			@requesters_limit ||= account.requester_limit.to_i
			redis_key = ::Itil::RedisKeys::REQUESTER_LIMIT_REACHED % {:account_id => self.account_id}
			if ((@requesters_limit - 10) <= requesters_count)
				$redis_others.set(redis_key, requesters_count)
			elsif (get_others_redis_key(redis_key))
				remove_others_redis_key redis_key
			end
		end

		 # def set_customer_privilege
		 # 	 if !department_head? || abilities.length != 1
		 # 	 	destroy_user_roles
		 # 	 end
		 # end

			def check_for_department_head_privilege
				return unless is_not_deleted? && !department_head? && !departments_as_head.blank?
				new_priv = privileges_adv
				new_priv[:gl] = new_priv[:gl].to_i | Role.privileges_mask([:department_head])
				self.privileges_adv = new_priv
			end

  		def destroy_user_departments
				department_users.includes(:department).find_each { |du| du.update(skip_user_push_to_central: true) }
  			department_users.destroy_all
  		end

  		def destroy_user_cabs
  			self.agent_groups.destroy_all unless self.parent
  		end

  		# when a agent is destroy/deactivated, folder's approval settings are updated 
  		# article approvals are then destroyed through folder callbacks
  		def cancel_approvals
  			return if parent

  			if Account.current.approvals_writes_to_service?
  				approvals.requested_approvals.where(approvable_type: ::Itil::Approval::NON_ITIL_TYPES_IN_MICROSERVICE).find_each { |approval| approval.cancel! }
  			else
  				approvals.requested_approvals.where.not(approvable_type: 'Solution::Article').find_each { |approval| approval.cancel! }
  			end
  		end

      def cancel_pending_rest_group_approvals
        pending_membership_approvals = account.approval_module_mappings.requested.agent_actions.where(actionable_data: id)
        pending_membership_approvals.each do |approval_mapping|
          approval_mapping.approvals.each { |approval| approval.update_column(:approval_status, ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) }
          approval_mapping.update_column(:approval_status, ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
        end
      end

		def process_group_filter(action)
			SidekiqWorker.enqueue_in(2.seconds, ::Workers::AddRequesterToGroups, { id: id, account_id: account_id, action: action, source: :itil_user_update })
		end

		def destroy_requester_groups
			requester_group_mappings.destroy_all if (@model_changes.include?(:deleted) && deleted?) || (@model_changes.include?(:helpdesk_agent) && agent?)
		end

  		def destroy_associated_delegations
  			self.delegation.destroy if self.delegation
  			delegatee_delegates = self.delegatee_delegates.includes(:user)
  			if delegatee_delegates.present?
  				delegatee_delegates.each do |delegate|
  					::Itil::Notifier.delegatee_converted_notification_to_delegator(delegate, self.name).deliver_custom
  					delegate.destroy
  				end
  			end
  		end
  	end
end