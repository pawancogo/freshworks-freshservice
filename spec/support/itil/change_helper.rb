module Itil::ChangeHelper
    include WorkspaceHelper
    MSF_COL_PREFIX = 'mscf_'
    def build_change(params = {}, group = nil)
        requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
        unless requester_id
            user = add_new_user(@account, skip_user_activation_email: true)
            requester_id = user.id
        end
        subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
        account_id =  group ? group.account_id : @account.id
        test_change = FactoryBot.build(:itil_change, :status => params[:status] || 1,
            :requester_id =>  requester_id,
            :subject => subject,
            :planned_start_date => params[:planned_start_date] || nil,
            :planned_end_date => params[:planned_end_date] || nil,
            :owner_id => params[:owner_id] || nil,
            :group_id => params[:group_id] || nil,
            :account_id => account_id,
            :release_id => params[:release_id],
            project_id: params[:project_id],
            workspace_id: params[:workspace_id] || ((Workspace.current && !Workspace.current.global?) ? Workspace.current.display_id : Workspace.primary_workspace_display_id),
            custom_field_attributes: params[:custom_field] || {},
            planned_effort: params[:planned_effort],
            sync_wlm: params[:sync_wlm],
            department_id: params[:department_id] || nil
            )
        test_change.build_change_body(:description => Faker::Lorem.paragraph)
        test_change.change_body_attributes = { description_html: test_change.description }
        if params[:attachments]
            test_change.attachments.build(:content => params[:attachments][:resource], 
                :description => params[:attachments][:description], 
                :account_id => test_change.account_id)
        end
        params[:change_type] ||= Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
        test_change.change_type = params[:change_type]
        test_change.category = params[:category] || nil
        test_change.group_id = group ? group.id : nil
        test_change.change_window_id = params[:change_window_id]
        test_change.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        test_change.created_at = params[:created_at] if params[:created_at]
        test_change.updated_at = params[:updated_at] if params[:updated_at]
        ActsAsTenant.current_tenant = @account
        test_change
    end

    def create_change(params = {}, group = nil)
        Account.current.clear_workspaces_from_cache
        Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        test_change = build_change(params, group)
        test_change.save
        Account.current.clear_workspaces_from_cache
        Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        test_change
    end

    def create_or_update_change_params(scoper=nil, params = {})
        change_params = {
            :subject => "New Change #{(Time.zone.now.to_f*1000).to_i}",
            :status => Itil::ChangeConstants::OPEN,
            :priority => Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low],
            :change_body_attributes => {"description_html"=>"<p>Testing</p>"}
        }
        if scoper
            change_params[:email] = @agent.email
            change_params[:subject] = scoper.subject
            change_params[:impact] = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:low]
            change_params[:risk] = Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:low]
            change_params[:change_type] = Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
            change_params[:priority] = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            change_params[:status] = Itil::ChangeConstants::OPEN
            change_params[:change_body_attributes] = {:description_html=>"<p>#{scoper.description}</p>"}
        else
            change_params[:email] = params[:email] || Faker::Internet.email
            change_params[:requester_id] = ""
            change_params[:group_id] = ""
            change_params[:department_id] = params[:department_id]
            change_params[:change_reason_attributes] = params[:change_reason_attributes] || {}
        end
        change_params
    end

    def create_review(params = {})
        FactoryBot.create(:itil_change_review,
            :user_id => params[:user_id] || @agent.id,
            :change_id => params[:change_id],
            :account_id => params[:account_id] || @account.id,
            :description => params[:description],
            :description_html => params[:description_html])
    end
  
    def update_change_state(params)
        change_state = params[:change].change_state
        change_state.assigned_at = params[:assigned_at] if params[:assigned_at]
        change_state.planning_at = params[:planning_at] if params[:planning_at]
        change_state.approval_at = params[:approval_at] if params[:approval_at]
        change_state.pending_release_at = params[:pending_release_at] if params[:pending_release_at]
        change_state.pending_review_at = params[:pending_review_at] if params[:pending_review_at]
        change_state.closed_at = params[:closed_at] if params[:closed_at]
        change_state.save
    end

    def create_change_with_ci cis
        itil_change_attrs = create_or_update_change_params
        itil_change_attrs[:planned_start_date] = Time.zone.now.beginning_of_week + 1.hour
        itil_change_attrs[:planned_end_date] = Time.zone.now.beginning_of_week + 2.hour

        post :create, params: { itil_change: itil_change_attrs }
        change = @account.itil_changes.find_by(subject: itil_change_attrs[:subject])

        xhr :put, :attach_ci,
            itil_change: {
                cmdb_requests_attributes: {
                    :item_ids => (cis.map(&:id)).join(",")
                }
            },
            :id => change.display_id,
            :format => 'js'
        change
    end

    def add_req_groups_for_rfc(portal_group_ids)
      account_additional_settings = @account.account_additional_settings_from_cache
      if account_additional_settings
        account_additional_settings.additional_settings[:change_request_group_ids] = portal_group_ids
        account_additional_settings.save!
      end
    end

    def portal_change_params(now)
      {
        "status"=>"1", 
        "subject"=> "New Change #{now}",
        "owner_id"=>"", 
        "change_body_attributes"=>{
            "description_html"=>"<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"
        }, 
        "cmdb_requests_attributes"=>{
            "item_ids"=>""
        }
      }
    end

    def requester_portal_itam_association_attributes(now, device42_cmdb_requests = '1,2')
        params = {
          'status' => '1',
          'subject' => "New Change #{now}",
          'owner_id' => '',
          'change_body_attributes' => {
            'description_html' => "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"
          }
        }

        unless device42_cmdb_requests.nil?
            params['device42_cmdb_requests_attributes'] = device42_cmdb_requests.is_a?(Hash) ? device42_cmdb_requests : { 'asset_ids' => device42_cmdb_requests, device_ids: device42_cmdb_requests, resource_ids: device42_cmdb_requests, businessapp_ids: device42_cmdb_requests }
        end
        params
    end

    def create_change_multiselect_dropdown_field(workspace_id = nil, escaped_choices = false, options = {})
        field_alias = Faker::Lorem.characters(number: 7)
        field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
        ms_count = Account.current.change_multi_select_fields_from_cache.count
        ms_count = ms_count + 1
        field_choices = [
            { 'label' => 'First Choice', 'position' => '0'},
            { 'label' => 'Second Choice', 'position' => '0'},
            { 'label' => 'Third Choice', 'position' => '0'}
        ]
        custom_field = FactoryBot.build(:itil_change_field.to_sym, label: SafeCustomFieldLabel.generate, active: true,
            description: Faker::Lorem.sentence(word_count: 2), type: "Itil::ChangeField", name: field_name,
            field_type: "custom_multi_select_dropdown", account_id: Account.current.id, choices: field_choices,
            picklist_values_attributes: multiselect_choices(escaped_choices), column_name: "#{MSF_COL_PREFIX}#{ms_count}", workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace.try(:display_id) )
        custom_field.build_field_mapping({ position: Account.current.change_fields.length + 1})
        custom_field.required = options[:required] if options[:required]
        custom_field.save
        ws = custom_field.workspace.make_current
        Account.current.clear_change_fields_from_cache
        Account.current.clear_change_multi_select_fields_from_cache
        create_pcr_field_mapping(@account.id, {workspace_id: ws.display_id, type: Itil::ChangeField})
        Workspace.current.change_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: ws.display_id)
        custom_field
    end

    def create_change_date_field(workspace_id = nil, escaped_choices = false, options = {})
        field_alias = Faker::Lorem.characters(number: 7)
        field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_date']}#{field_alias}_#{@account.id}"
        custom_field = FactoryBot.build(:itil_change_field.to_sym, label: SafeCustomFieldLabel.generate, active: true,
            description: Faker::Lorem.sentence(word_count: 2), type: "Itil::ChangeField", name: field_name,
            field_type: "custom_date", account_id: Account.current.id)
        custom_field.workspace_id = workspace_id if workspace_id.present?
        custom_field.required = options[:required] if options[:required]
        custom_field.save
        Account.current.clear_change_multi_select_fields_from_cache
        custom_field
    end

    def multiselect_choices(escaped_choices = false)
        return [{'value' => 'First Choice', 'position' => 1}, {'value' => 'Second Choice', 'position' => 2}, {'value' => 'Third Choice', 'position' => 3}, {'value' => 'none', 'position' => 4}] unless escaped_choices
        [{'value' => '&amp; First Choice', 'position' => 1}, {'value' => '&amp; Second Choice', 'position' => 2}]
    end

    def create_change_lookup_field(options = {})
        field_alias = options[:field_alias] || Faker::Lorem.characters(number: 7)
        field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']}#{field_alias}_#{@account.id}"
        lookup_count = Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup] - Account.current.memoized_change_lookup_fields.count
        custom_field = FactoryBot.build(:itil_change_field.to_sym, label: SafeCustomFieldLabel.generate, active: true,
            description: Faker::Lorem.sentence(word_count: 2), type: "Itil::ChangeField", name: field_name,
            field_type: "custom_lookup", account_id: Account.current.id, column_name: "#{Import::CustomField::LF_VIR_COL_PREFIX}#{"%02d" % lookup_count}" )
        data_source = options[:data_source] || 4
        condition = options[:condition] || []
        field_options = {'meta' => {'visible_in_portal' => true, 'editable_in_portal' => true }, 'data_source' => (data_source.to_s.starts_with?('bo_') ? data_source : LookupFields::Constants::DATA_SOURCES[data_source][0]).to_s, 'conditions' => condition}
        field_options.merge!('bo_id' => options[:bo_id]) if options[:bo_id]
        custom_field.field_options = field_options
        custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        custom_field.build_field_mapping({ position: Account.current.change_fields.length + 1})
        custom_field.save
        Account.current.clear_change_fields_from_cache
        ws = custom_field.workspace.make_current
        Account.current.clear_change_multi_select_fields_from_cache
        create_pcr_field_mapping(@account.id, {workspace_id: ws.display_id, type: Itil::ChangeField})
        Workspace.current.change_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: ws.display_id)
        custom_field
    end

    def create_change_multi_lookup_field(options = {})
        field_alias = options[:field_alias] || Faker::Lorem.characters(number: 7)
        field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
        lookup_count = Import::CustomField::NON_FLEXI_LIMITS[:custom_multi_lookup] - Account.current.memoized_change_multi_lookup_fields.count
        custom_field = FactoryBot.build(:itil_change_field.to_sym, label: SafeCustomFieldLabel.generate, active: true,
            description: Faker::Lorem.sentence(word_count: 2), type: "Itil::ChangeField", name: field_name,
            field_type: "custom_multi_lookup", account_id: Account.current.id, column_name: "#{MSF_COL_PREFIX}#{lookup_count}" )
        custom_field.field_options = {}
        data_source = options[:data_source] || 4
        custom_field.field_options = {'meta' => {'visible_in_portal' => true, 'editable_in_portal' => true }, 'data_source' => (data_source.to_s.starts_with?('bo_') ? data_source : LookupFields::Constants::DATA_SOURCES[data_source][0]).to_s, 'bo_id' => options[:bo_id], 'conditions' => options[:conditions]}
        custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        custom_field.build_field_mapping({ position: Account.current.change_fields.length + 1})
        custom_field.label = options[:field_alias] if options[:field_alias]
        custom_field.save
        Account.current.clear_change_fields_from_cache
        ws = custom_field.workspace.make_current
        Account.current.clear_change_multi_select_fields_from_cache
        create_pcr_field_mapping(@account.id, {workspace_id: ws.display_id, type: Itil::ChangeField})
        Workspace.current.change_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: ws.display_id)
        custom_field
    end

  def export_params_constructor
    export_params = {
      data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
      state_filter: 'created_at',
      date_filter: '30',
      start_date: '',
      end_date: '',
      export_fields: {
        display_id: 'Change Id', subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', impact_name: 'Impact',
        department_name: 'Department', requester_info: 'Requester', owner: 'Agent Name', group_name: 'Group', created_at: 'Created Time', risk_type: 'Risk',
        closed_at: 'Closed Time', updated_at: 'Last Updated Time', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item',
        planned_start_date: 'Planned Start Date', planned_end_date: 'Planned End Date', change_type_name: 'Change Type',
        approval_status_name: 'Change Approval Status', change_window_name: 'Maintenance Window', plan__change_reason: 'Planning - Reason for Change',
        plan__change_impact: 'Planning - Impact', plan__change_plan: 'Planning - Rollout Plan', plan__backout_plan: 'Planning - Backout Plan'
      },
      custom_fields: {}
    }
    export_params
  end

    def create_change_planning_field(options = {})
        account = options[:account] || Account.current
        custom_planning_field = account.change_planning_fields.build({ label: options[:label] || Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: { 'meta' => { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } }, description: '', active: true, position: 22, choices: [] })
        # Avoid names that match Change column readers (priority, status, …); Faker words can collide.
        custom_planning_field.name = options[:name] || "cfp_spec_#{SecureRandom.hex(8)}"
        custom_planning_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        custom_planning_field.build_field_mapping({ position: nil, field_type: 'planning_field' })
        custom_planning_field.save
        custom_planning_field.clear_change_planning_fields_cache
        custom_planning_field
    end

    def update_requester_field_meta(requester_field_users_populate = false)
        requester_field = @account.change_fields.find_by(field_type: :default_requester)
        requester_field_options = { 'meta': { 'visible_in_portal': true, 'editable_in_portal':true, 'required_in_portal':false, 'populate_users': requester_field_users_populate } }
        requester_field.update(field_options: HashWithIndifferentAccess.new(requester_field_options))
        @account.clear_change_fields_from_cache
    end

    def remove_requester_populate_users_meta
        requester_field = @account.change_fields.find_by(field_type: :default_requester)
        requester_field_options = { 'meta': { 'visible_in_portal': true, 'editable_in_portal':true, 'required_in_portal':false } }
        requester_field.update(field_options: HashWithIndifferentAccess.new(requester_field_options))
        @account.clear_change_fields_from_cache
    end

    def change_associations_count(item)
        associations_count = 0
        assoc_modules = []
        associations_count += item.list_incidents.visible.size
        assoc_modules << 'ticket' if associations_count > 0
        count = item.list_problems.visible.size
        assoc_modules << 'problem' if count > 0
        associations_count += count
        count = item.list_incidents_caused.visible.size
        associations_count += count
        assoc_modules << 'ticket_caused' if count > 0
        associations_count += fetch_archival_ticket_association(assoc_modules, item) if current_account.ticket_archival?
        if item.release&.from_non_archived_ws.present?
            associations_count += 1
            assoc_modules << 'release'
        end
        if current_account.features_included?(:project) && item.project_id
            associations_count += 1
            assoc_modules << 'project'
        end
        return associations_count, assoc_modules
    end

    def fetch_archival_ticket_association(assoc_modules, item)
        associations_count = item.archived_tickets.exclude_archived_ws.size
        assoc_modules << 'archived_ticket' if associations_count > 0
        count = item.archived_tickets_caused.exclude_archived_ws.size
        associations_count += count
        assoc_modules << 'archived_ticket_caused' if count > 0
        associations_count
    end

    def build_change_review(change)
        review = change.build_change_review
        review.description_html = Faker::Lorem.characters(number: 10)
        review.save
    end

    def wrap_cname(params)
        { change: params }
    end

    def create_entity(params = {}, group = nil)
        create_change(params, group)
    end

    def enable_move_ws_checks
      @agent.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).call
      end
      @accessible_workspace = create_workspaces({template_type: 1})
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[view_ci view_changes manage_changes delete_changes edit_changes move_changes])
      RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: @accessible_workspace.display_id}, user_obj: @agent}).call
      @agent.workspace_privileges.create(workspace_id: @accessible_workspace.display_id)
      @agent.workspace_privileges.create(workspace_id: Workspace.primary_workspace_display_id)
      @agent.workspace_privileges.create(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def move_ws_values
      pw_id = Workspace.primary_workspace.display_id
      @group = create_group(@account, workspace_id: pw_id)
      @agent_group = @agent.agent_groups.create(group_id: @group.id, observer: false, workspace_id: pw_id)
      @move_change = create_change(workspace_id: pw_id)
      @move_params = { workspace_id: pw_id, group_id: @group.id, owner_id: @agent_group.user_id }
    end
end
