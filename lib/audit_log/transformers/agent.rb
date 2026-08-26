# frozen_string_literal: true
class AuditLog::Transformers::Agent < AuditLog::Transformers::Base
  AGENT_UPDATE_SUMMARY_EXCLUSION_KEYS = %i[opt_in_for_analytics opt_out_of_analytics reactivated reverted_agent assumed_agent occasional groups skills_added skills_removed skills_enabled skills_disabled].freeze
  def transform_description
    send(@entry[:content][:type])
  end

  def agent
    @agent = @entry[:content][:properties] || {}
    @user_association = @entry.dig(:content, :associations, :user) || {}
    @skill_association = @entry.dig(:content, :associations, :skills) || []
    return humanize_state_changes(@action, @entry[:content][:changes] || {})
  end
  def workspace_privilege
    @workspace = @entry[:content][:properties] || {}
    workspace_privilege_humanize_state_changes(@action)
  end

  def object_type(content)
    return "agent" if ["user", Workspace::WS_PRIVILEGE].include?(content[:type])
    content[:type]
  end

  def object_name(properties)
      @entry[:content][:type].eql?(Workspace::WS_PRIVILEGE) ? properties[:agent_name] : properties[:name]
  end

  def workspace_obj(properties)
    id = properties[:workspace_display_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    logo, logo_id, logo_icon = workspace_logo(properties, id)
    { workspace_id: id, workspace_name: workspace_name(properties), workspace_logo: logo.presence, logo_id: logo_id.presence, logo_icon: logo_icon.presence }
  end

  def workspace_name(properties)
    # default value is added until payload is pushed with workspace name
    return properties.dig(:workspace_name) if @entry[:content][:type].eql?('agent') && @entry.dig(:content, :changes, :groups).present?
    return properties.dig(:workspace, :name) || I18n.t('audit_log.workspace.global_workspace')
  end

  def workspace_logo(properties, id)
    return if id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    logo_attributes = get_workspace_logo_from_memcache(id)
    return logo_attributes.dig(:ws_logo_meta, :workspace_logo), logo_attributes.dig(:ws_logo_meta, :logo_id), logo_attributes.dig(:ws_logo_meta, :logo_icon) if logo_attributes&.dig(:ws_logo_meta).present?
    return properties.dig(:workspace_logo), properties.dig(:logo_id) if @entry[:content][:type].eql?('agent') && @entry.dig(:content, :changes, :groups).present?
    return properties.dig(:workspace, :workspace_logo), properties.dig(:workspace, :logo_id)
  end

  private

  def t(key, options)
    if @entry[:content][:type] == Workspace::WS_PRIVILEGE
      I18n.t("audit_log.workspace.#{key}", **options)
    else
      I18n.t("audit_log.agent.description_audit_enhanced.#{key}", **options)
    end
  end

  def audit_object_id
    if @entry[:content][:type] == Workspace::WS_PRIVILEGE
      @entry.dig(:content, :properties, :agent_id)
    else
      @entry.dig(:content, :properties, :id)
    end
  end

  def humanize_cf_state_changes(custom_field, cf_data, cf_state_change, column, value, index = 1)
    if column.include?('cf_date')
      value[index] = DateTime.parse(cf_state_change).strftime('%d %b, %Y')
    elsif column.include?('cf_boolean')
      value[index] = (cf_state_change.to_s == "true") ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
    else
      value[index] = %w(text paragraph phone_number).include?(cf_data.dig("#{custom_field}", :type)&.to_s) ? CGI::escapeHTML(cf_state_change.to_s) : cf_state_change
    end
  end

  def get_email_string(email)
    # In UI view don't show email
    # In export don't show email if not present
    # we're not handling this in export anymore
    return " (#{email})"
  end

  ROLE_SCOPES = {
                  User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] => "js_translations.filter_component.agent_operators.all_groups",
                  User::SCOPE_MAPPING_BY_TOKEN["member_groups"] => "js_translations.filter_component.agent_operators.member_of_groups_observer_enabled",
                  User::SCOPE_MAPPING_BY_TOKEN["specified_groups"] => "js_translations.filter_component.agent_operators.groups",
                  User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] => "js_translations.filter_component.agent_operators.items_assigned"
  }
  def scope_group_details(scope, group_id)
    "#{I18n.t(ROLE_SCOPES[scope])} #{ group_id ? Account.current.groups.find_by(id: group_id)&.name.to_s.presence || "(#{I18n.t("common_js_translations.deleted_group")})" : "" }"
  end
  def humanize_state_changes(action, changes)
    non_viewable_fields = (!Account.current.old_sandbox?) ? User.current.non_viewable_contact_fields.map(&:name) : []
    key = Account.current.msp_enabled? ? 'company' : 'department'
    case action.to_sym
    when :create
      content_key = 'creation_with_'
      license_type = nil
      if Account.current.business_agent_type_addon?
        content_key = 'creation_addon_with_'
        license_type = t(@agent.fetch(:license_type, 'it_agent'), {})
      end
      humanized_changes = []
      agent_type = (@agent[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
      roles = ((changes[:roles] || {})[:add]) || {}
      if roles.blank?
        content_key = Account.current.business_agent_type_addon? ? 'creation_addon_without_' : 'creation_without_'
      end
      role_names = roles.collect { |r| r[:name].to_s }.join(', ') rescue ""
      humanized_changes << Array.wrap(t("#{content_key}#{'role'.pluralize(roles.size)}", {
          agent_name: @agent[:name],
          agent_type: agent_type.downcase,
          agent_email: @agent[:email],
          role_names: role_names,
          license_type: license_type }))
      (changes || {}).map do|attribute, state_change|
          case attribute
          when :signature_html
            humanized_changes << t('signature_update_summary', {}) if state_change[1].delete("<p><br></p>").present?
          end
        end
      humanized_changes << t('title_update', {
          old_title: I18n.t("activities.none"),
          new_title: @user_association[:job_title]
        }) unless @user_association[:job_title].nil?
      humanized_changes << t('work_phone_update', {
          old_phone_no: I18n.t("activities.none"),
          new_phone_no: @user_association[:phone]
        }) unless @user_association[:phone].nil?
      humanized_changes << t('mobile_phone_update', {
          old_mobile: I18n.t("activities.none"),
          new_mobile: @user_association[:mobile]
        }) unless @user_association[:mobile].nil?
      humanized_changes << t('level_create', {
          level: @agent[:scoreboard_level]
        }) unless @agent[:scoreboard_level].nil?
      humanized_changes << t('time_zone_create', {
          time_zone: @user_association[:time_zone]
        }) unless @user_association[:time_zone].nil?
      humanized_changes << t('time_format_create', {
          time_format: @user_association[:time_format].chomp('h') + "-#{I18n.t("date.hour").capitalize}"
        }) unless @user_association[:time_format].nil?
      humanized_changes << t('language_create', {
          language: Language.by_code(@user_association[:language])&.name
        }) unless @user_association[:language].nil?
      humanized_changes << t('mark_as_vip_create', {
          status: @user_association[:vip_user] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        }) unless @user_association[:vip_user].nil?
      humanized_changes << t('api_key_enabled_create', {
          status: @user_association[:api_key_enabled] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        }) if !@user_association[:api_key_enabled].nil?
      humanized_changes << t('location_create', {
          location: @user_association[:location_name]
        }) unless @user_association[:location_name].nil?
      humanized_changes << t("#{key}_create", {
          "#{key}": @user_association[:department_names].to_a.join(", ")
        }) if @user_association[:department_names].present?
      humanized_changes << t('can_see_tickets_assc_dept_create', {
          status: @user_association[:can_see_all_tickets_from_associated_departments] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        }) unless @user_association[:can_see_all_tickets_from_associated_departments].nil?
      humanized_changes << t('reporting_manager_create', {
          manager_name: @user_association[:reporting_manager][:user][:name]
        }) unless @user_association[:reporting_manager].nil?
      humanized_changes << t('address_update', {
          from_addr: I18n.t("activities.none"),
          to_addr: @user_association[:address]
        }) unless @user_association[:address].nil?
      humanized_changes << t('background_info_update', {
          old_info: I18n.t("activities.none"),
          new_info: @user_association[:description]
        }) unless @user_association[:description].nil?
      @user_association[:custom_fields]&.each do |custom_field|
          value = custom_field[:value]
          if value.nil?
            value = I18n.t("activities.none")
          elsif custom_field[:type] == "date"
            value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
          elsif custom_field[:type] == "checkbox"
            value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
          next if custom_field[:value].nil?
          humanized_changes << (non_viewable_fields.include?(custom_field[:name]) ? t('restricted_field_set', {
            field_name: custom_field[:label]}) :
            t('custom_field_set', {
              field_name: custom_field[:label],
              value: (custom_field[:type] == "paragraph" || custom_field[:type] == "text" || custom_field[:type] == "phone_number") ? CGI::escapeHTML(value.to_s) : value
            }))
        end
      humanized_changes.compact
    when :delete
      if changes[:deactivated]
        Array.wrap(t('deactivation', {
          agent_name: @agent[:name],
          agent_email: @agent[:email],
          agent_email_placeholder: get_email_string(@agent[:email])
        }))
      else
        Array.wrap(t('deletion', {
          agent_name: @agent[:name],
          agent_email: @agent[:email] }))
      end
    when :destroy
      if changes[:deactivated]
          Array.wrap(t('deactivation', {
            agent_name: @agent[:name],
            agent_email: @agent[:email],
            agent_email_placeholder: get_email_string(@agent[:email])
          }))
        else
          Array.wrap(t('forget_user', {
            agent_name: @agent[:name],
            agent_email: @agent[:email]
          }))
        end
    when :update
      humanized_changes = []
      (changes || {}).map do |attribute, state_change|
        case attribute
        when :name
          first_name_value = @entry.dig(:content, :changes, :first_name)
          last_name_value = @entry.dig(:content, :changes, :last_name)
          if first_name_value && last_name_value
            old_name = [first_name_value[0], last_name_value[0]].compact.join(' ').strip
            new_name = [first_name_value[1], last_name_value[1]].compact.join(' ').strip
            old_name = old_name.presence || I18n.t("activities.none")
            new_name = new_name.presence || I18n.t("activities.none")
            humanized_changes << t('name_update', {
              agent_old_name: old_name,
              agent_new_name: new_name
            })
          end
        when :first_name
          humanized_changes << t('first_name_update', {
            agent_old_first_name: state_change[0],
            agent_new_first_name: state_change[1] })
        when :last_name
          humanized_changes << t('last_name_update', {
            agent_old_last_name: state_change[0],
            agent_new_last_name: state_change[1] })
        when :email
          humanized_changes << t('email_update', {
            agent_old_email: state_change[0],
            agent_new_email: state_change[1] })
        when :license_type
          previous_license_type = t(state_change[0], {})
          update_license_type = t(state_change[1], {})
          humanized_changes << t('license_type', {
            user_performed: @actor[:name],
            changed_user: @agent[:name],
            changed_user_email: @agent[:email],
            updated_license_type: update_license_type,
            previous_license_type: previous_license_type
          })
        when :occasional
          humanized_changes << (@agent[:occasional] ?
                                  t('occasional', {user_performed: @actor[:name],
                                                   changed_user: @agent[:name],
                                                   user_email_placeholder: get_email_string(@actor[:email]),
                                                   changed_user_placeholder: get_email_string(@agent[:email])
                                  }) :
                                  t('fulltime', {user_performed: @actor[:name],
                                                 changed_user: @agent[:name],
                                                 user_email_placeholder: get_email_string(@actor[:email]),
                                                 changed_user_placeholder: get_email_string(@agent[:email])
                                  })) unless state_change[1].nil?
        when :groups
          if state_change[:add].is_a?(Array)
            state_change[:add].map do |group|
              humanized_changes << t('group_association', { agent_name: @agent[:name],
                                                            agent_email: @agent[:email],
                                                            group_name: group[:name],
                                                            as_type: group[:observer] ? I18n.t('agent.observer_scope') : I18n.t('agent.member_scope')
              })
            end
          end
          if state_change[:update].is_a?(Array)
            state_change[:update].map do |group|
              from = (group.key?(:observer) && group[:observer][1] == true) ? I18n.t("agent.member_scope") : I18n.t("agent.observer_scope")
              to = (group.key?(:observer) && group[:observer][1] == true) ? I18n.t("agent.observer_scope") : I18n.t("agent.member_scope")
              humanized_changes << t('group_modification', { agent_name: @agent[:name],
                                                             agent_email: @agent[:email],
                                                             group_name: group[:name],
                                                             from: from,
                                                             to: to,
                                                             as_type: ''
              })
            end
          end
          if state_change[:remove].is_a?(Array)
            state_change[:remove].map do |group|
              humanized_changes << t('group_disassociation', { agent_name: @agent[:name],
                                                               agent_email: @agent[:email],
                                                               group_name: group[:name],
                                                               as_type: group[:observer] ? I18n.t("agent.observer_scope") : I18n.t("agent.member_scope"),
              })
            end
          end
        when :roles
          if state_change[:add].is_a?(Array)
            roles = state_change[:add]
            if roles.size == 1
              humanized_changes << t('role_association', {
                agent_name: @agent[:name],
                agent_email: @agent[:email],
                role_name: (roles.first || {})[:name],
                for_scope: scope_group_details((roles.first || {})[:scope], (roles.first || {})[:group_id])
              })
            elsif roles.size > 1
              roles.each do |role| humanized_changes << t('role_association', {
                  agent_name: @agent[:name],
                  agent_email: @agent[:email],
                  role_name: role[:name],
                  for_scope: scope_group_details(role[:scope], role[:group_id])

                })  end
            end
          end
          if state_change[:remove].is_a?(Array)
            roles = state_change[:remove]
            if roles.size == 1
              humanized_changes << t('role_disassociation', {
                agent_name: @agent[:name],
                agent_email: @agent[:email],
                role_name: (roles.first || {})[:name],
                for_scope: scope_group_details((roles.first || {})[:scope], (roles.first || {})[:group_id])
              })
            elsif roles.size > 1
              roles.each do |role| humanized_changes << t('role_disassociation', {
                  agent_name: @agent[:name],
                  agent_email: @agent[:email],
                  role_name: role[:name],
                  for_scope: scope_group_details(role[:scope], role[:group_id])
                })end
            end
          end
        when :forget, :opt_in_for_analytics, :opt_out_of_analytics
          humanized_changes << Array.wrap(t(attribute, {
            type: I18n.t('Agent'),
            user_name: @agent[:name],
            agent_email_placeholder: get_email_string(@agent[:email]),
          }))
        when :reactivated
          humanized_changes << Array.wrap(t('reactivation', {
            agent_name: @agent[:name],
            agent_email: @agent[:email],
            agent_email_placeholder: get_email_string(@agent[:email])
          }))
        when :blocked
          convert_type = state_change[0] ? 'unblocked' : 'blocked'
          humanized_changes << Array.wrap(t(convert_type, {
              agent_name: @agent[:name],
              agent_email: get_email_string(@agent[:email])
          }))
        when :assumed_agent
          humanized_changes << t('assumed_agent', {
            original_user: state_change[0],
            assumed_user:  state_change[1],
            og_email_placeholder: get_email_string(@actor[:email]),
            as_email_placeholder: get_email_string(@agent[:email])
          })
        when :reverted_agent
          humanized_changes << t('reverted_agent', {
            original_user: state_change[0],
            og_email_placeholder: get_email_string(@actor[:email]),
          })
        when :text_uc01
          last_app_login = [ state_change[0][:user_preferences][:last_app_login_time], state_change[1][:user_preferences][:last_app_login_time] ] rescue []
          time_format_change = [ state_change[0][:user_preferences][:time_format], state_change[1][:user_preferences][:time_format] ] rescue []
          if last_app_login.present? && last_app_login[0] != last_app_login[1]
            humanized_changes << t('last_app_login_update', { })
          elsif time_format_change[0] != time_format_change[1]
            humanized_changes << t('time_format_update', {
              old_time_format: "#{time_format_change[0]&.chomp('h')}-#{I18n.t("date.hour").capitalize}",
              new_time_format: "#{time_format_change[1]&.chomp('h')}-#{I18n.t("date.hour").capitalize}" })
          else
            humanized_changes << t('agent_preferences', { })
          end
        when :job_title
          humanized_changes << t('title_update', {
            old_title: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
            new_title: state_change[1].nil? ? I18n.t("activities.none") : state_change[1] })
        when :phone
          humanized_changes << t('work_phone_update', {
            old_phone_no: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
            new_phone_no: state_change[1].nil? ? I18n.t("activities.none") : state_change[1] })
        when :mobile
          humanized_changes << t('mobile_phone_update', {
            old_mobile: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
            new_mobile: state_change[1].nil? ? I18n.t("activities.none") : state_change[1] })
        when :reporting_manager_id
          humanized_changes << t('reporting_manager_update', {
            old_manager: state_change[0].nil? ? I18n.t("activities.none") : (Account.current.users.find_by(id: state_change[0]).presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})"),
            new_manager: state_change[1].nil? ? I18n.t("activities.none") : (Account.current.users.find_by(id: state_change[1]).presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})") })
        when :time_zone
          humanized_changes << t('time_zone_update', {
            old_time_zone: state_change[0],
            new_time_zone: state_change[1] })
        when :language
          humanized_changes << t('language_update', {
            old_language: state_change[0].blank? ? I18n.t("activities.none") : Language.by_code(state_change[0]).name,
            new_language: state_change[1].blank? ? I18n.t("activities.none") : Language.by_code(state_change[1]).name
          })
        when :scoreboard_level_id
          humanized_changes << t('level_update', {
            old_level: state_change[0].nil? ? I18n.t("activities.none") : (Account.current.scoreboard_levels.find_by(id: state_change[0])&.name.presence || "(#{I18n.t("common_js_translations.deleted_level")})"),
            new_level: state_change[1].nil? ? I18n.t("activities.none") : (Account.current.scoreboard_levels.find_by(id: state_change[1])&.name.presence || "(#{I18n.t("common_js_translations.deleted_level")})") })
        when :vip_user
          humanized_changes << t('mark_as_vip_update', {
            old_status: if state_change[0] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end,
            new_status: if state_change[1] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end })
        when :api_key_enabled
          humanized_changes << t('api_key_enabled_update', {
            old_status: if state_change[0] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end,
            new_status: if state_change[1] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end })
        when :location_id
          humanized_changes << t('location_update', {
            old_location: state_change[0].nil? ? I18n.t("activities.none") : (Account.current.cmdb_locations.find_by(id: state_change[0])&.name.presence || "(#{I18n.t("common_js_translations.deleted_location")})"),
            new_location: state_change[1].nil? ? I18n.t("activities.none") : (Account.current.cmdb_locations.find_by(id: state_change[1])&.name.presence || "(#{I18n.t("common_js_translations.deleted_location")})") })
        when :address
          humanized_changes << t('address_update', {
            from_addr: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
            to_addr: state_change[1].nil? ? I18n.t("activities.none") : state_change[1] })
        when :signature_html
          humanized_changes << t('signature_update_summary', {})if state_change[1].present?
        when :description
          humanized_changes << t('background_info_update', {
            old_info: state_change[0].nil?  ? I18n.t("activities.none") : state_change[0],
            new_info: state_change[1].nil?  ? I18n.t("activities.none") : state_change[1]
          })
        when :department
          department_details = @entry.dig(:content, :changes, :department)
          # here department_collection, humanize_update is a lambda function we use it to reduce redundant line
          department_collection = -> (key) { department_details[:"#{key}"].collect { |d| d[:name] }.join(', ') rescue "" }
          # In humanize_update lambda function 'key' is department/company based on the msp flag
          humanize_update = -> (key_check, department_mode) { humanized_changes << t("#{key_check}", "#{key}": department_mode) }
          department_add = department_collection.call("add")
          department_remove = department_collection.call("remove")
          key_check = "agent_#{key}_association" if department_add.present?
          humanize_update.call(key_check, department_add) if key_check.present?
          key_check = ""
          key_check = "agent_#{key}_disassociation" if department_remove.present?
          humanize_update.call(key_check, department_remove) if key_check.present?
        when :department_head
          # here status_details is a lambda function we use it to reduce redundant line
          status_details = -> (key) { key ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") }
          humanized_changes << t('can_see_tickets_assc_dept_update', {
            old_status:  status_details.call(state_change[0]),
            new_status:  status_details.call(state_change[1]) })
        when :custom_fields
          # cf[:column] can be cleaned after 6 months from deployment date
          cf_data = @user_association[:custom_fields].each_with_object({}) do |cf, hash|
            hash[cf[:column]] = cf
            hash[cf[:name]] = cf
          end
          (state_change || {}).map do |cf, cf_state_change|
            value = [I18n.t("activities.none"), I18n.t("activities.none")]
            if cf_state_change.nil?
              cf_state_change = cf[:value]
              cf = cf[:name]
            end
            column = cf_data.dig("#{cf}", :column) || ''
            # As part of the model changes with column names we explored the jolt spec's to handle two types of payloads
            # which causes issue in the changes with old value as nil, so for create case's we are handling explicitly in
            # itildesk post 6 months the jolt can be changed to support a single payload since all the user payloads will
            # have only new version of changes without column names (Feb 21 2025).
            if !cf_state_change.is_a?(Array)
              humanize_cf_state_changes(cf, cf_data, cf_state_change, column, value)
            else
              (0..1).each do |i|
                humanize_cf_state_changes(cf, cf_data, cf_state_change[i], column, value, i) if !cf_state_change[i].nil?
              end
            end
            is_viewable_field = !non_viewable_fields.include?(cf_data.dig("#{cf}", :name))
            next unless cf.blank? || (cf.to_s.include?("cf_") && value[0] != value[1])
            field_name = cf_data["#{cf}"].nil? ? "(#{I18n.t("common_js_translations.deleted_field")})" : cf_data.dig("#{cf}", :label)
            humanized_changes << (is_viewable_field ? t('custom_field_update', {
              field_name: field_name,
              old_info: value[0],
              new_info: value[1]
            }) : t('custom_field_update_pvt_msg', {field_name: field_name}))
          end
        when :skills_added
          skill_changes('associated', state_change, humanized_changes)
        when :skills_removed
          skill_changes('dissociated', state_change, humanized_changes)
        when :skills_enabled
          skill_changes('enabled', state_change, humanized_changes)
        when :skills_disabled
          skill_changes('disabled', state_change, humanized_changes)
        end
        humanized_changes.compact!
        humanized_changes.insert(0, t('general_agent_update_summary', { agent_name: @agent[:name] })) if (not humanized_changes.include? "#{t('general_agent_update_summary', { agent_name: @agent[:name] })}") && AGENT_UPDATE_SUMMARY_EXCLUSION_KEYS.all? { |s| !changes.key? s } && humanized_changes.length() > 1
      end
      humanized_changes.compact
    end
  end

  def workspace_privilege_humanize_state_changes(action)
    @humanized_changes = []
    case action.to_sym
    when :create
      workspace_privilege_create
    when :update
      workspace_privilege_update
    when :destroy
      workspace_privilege_update
      admin_changes(:destroy, @entry.dig(:content, :properties, :leader))
    else
      return
    end
    @humanized_changes.compact
  end

  def workspace_privilege_create
    @roles = @entry.dig(:content, :changes, :roles)
    span_property = "<span class = 'no-bold'> (#{I18n.t("mailer_notifier.role.one")}) </span>"
    @role_names = @roles[:add].collect { |r| r[:name].to_s + span_property }.join(', ') rescue ""
    if @roles.present?
      @role_add = roles_details(:add)
      role_changes(:create, @entry.dig(:content, :properties, :leader))
    else
      admin_changes(:create, @entry.dig(:content, :properties, :leader))
    end
  end

  def scope_mapping(scope, group_id)
    updated_scopes = { User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] => Account.current.more_than_one_workspace? ? "js_translations.filter_component.agent_operators.all_groups_ws" : "js_translations.filter_component.agent_operators.all_groups" }
    updated_groups = (group_id ? Account.current.groups.find_by(id: group_id)&.name.to_s.presence || "(#{I18n.t("common_js_translations.deleted_group")})" : "")
    (scope == (User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"])) ? I18n.t(updated_scopes[scope]) + " " + updated_groups : I18n.t(ROLE_SCOPES[scope]) + " " + updated_groups
  end
  def scope_validation(scope, group_id)
    workspace_association = @entry.dig(:content, :properties, :workspace) || {}
    (workspace_association[:name] == "Global") ? "" : scope_mapping(scope, group_id)
  end
  def roles_details(key)
    role_name = "<span class = 'no-bold'> (#{I18n.t("mailer_notifier.role.one")}) </span>"
    return @roles[key].collect { |r| r[:name].to_s + role_name + scope_validation(r[:scope], r[:group_id]) }.join(', ') rescue ""
  end

  def workspace_privilege_update
    @roles = @entry.dig(:content, :changes, :roles)
    return if @roles.blank?
    if @roles[:add].present?
      @role_add = roles_details(:add)
      @role_remove = roles_details(:remove)
      role_changes(:update, @entry.dig(:content, :properties, :leader))
    else
      @role_remove = roles_details(:remove)
      role_changes(:update, @entry.dig(:content, :properties, :leader))
    end
  end

  def admin_changes(action, leader)
    @humanized_changes << (leader ? t("#{action}.admin", { agent_name: @entry.dig(:content, :properties, :agent_name), email: @entry.dig(:content, :properties, :agent_email) }) :
                             t("#{action}.agent", { agent_name: @entry.dig(:content, :properties, :agent_name), email: @entry.dig(:content, :properties, :agent_email), workspace_name: @entry.dig(:content, :properties, :workspace, :name) }))
  end

  def humanize_create(span_details, key_check, role_mode)
    @humanized_changes << span_details + t( "#{key_check}", { agent_name: @entry.dig(:content, :properties, :agent_name), email: @entry.dig(:content, :properties, :agent_email), workspace_name: @entry.dig(:content, :properties, :workspace, :name), roles: role_mode  }).chomp(I18n.t("mailer_notifier.role.one").downcase).chomp(I18n.t("mailer_notifier.role.other").downcase) + '</span>'
  end
  def humanize_update(span_details, key_check, role_mode)
    (@humanized_changes << span_details + t( "#{key_check}", { agent_name: @entry.dig(:content, :properties, :agent_name), email: @entry.dig(:content, :properties, :agent_email), roles: role_mode  }).chomp(I18n.t("mailer_notifier.role.one").downcase).chomp(I18n.t("mailer_notifier.role.other").downcase) + '</span>') if key_check.present?
  end
  def role_changes(action, leader)
    key_check = ""
    span_details = '<span class = "role-scope-change">'
    case action
    when :create
      key_check = "create.agent_with_#{'role'.pluralize(@roles[:add].size)}"
      humanize_create(span_details, key_check, @role_add)
    when :update
      key_check = "update.agent_#{'role'.pluralize(@roles[:add].size)}_association" if @roles[:add].present?
      humanize_update(span_details, key_check, @role_add)
      key_check = ""
      key_check = "update.agent_#{'role'.pluralize(@roles[:remove].size)}_disassociation" if @roles[:remove].present?
      humanize_update(span_details, key_check, @role_remove)
    end
    @humanized_changes << t("#{action}.admin", { agent_name: @entry.dig(:content, :properties, :agent_name), email: @entry.dig(:content, :properties, :agent_email) }) if leader
  end

  def skill_changes(action, skill_ids, humanized_changes)
    return humanized_changes if skill_ids.blank?

    skills = @skill_association.select { |skill| skill_ids.include?(skill[:id].to_i) }
    if skills.one?
      humanized_changes << t("skill_#{action}", skill_name: skills.first[:name], proficiency: SkillCore::Constants::PROFICIENCY_LEVELS[skills.first[:proficiency]])
    else
      humanized_changes << t("skill_#{action}_bulk", skill_count: skills.size)
      grouped_by_proficiency = skills.group_by { |skill| skill[:proficiency] }
      SkillCore::Constants::PROFICIENCY_LEVELS.each do |proficiency_key, proficiency_name|
        prof_skills = grouped_by_proficiency[proficiency_key]
        next if prof_skills.blank?

        skill_names = prof_skills.map { |skill| skill[:name] }
        humanized_changes << t("skills_name_with_proficiency", proficiency: proficiency_name, count: skill_names.size, skill_names: skill_names.join("<br>"))
      end
    end

    humanized_changes
  end
end
