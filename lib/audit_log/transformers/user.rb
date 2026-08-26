# frozen_string_literal: true
class AuditLog::Transformers::User < AuditLog::Transformers::Base
  def transform_description
    send(@entry[:content][:type])
  end

  def user
    @user = @entry[:content][:properties] || {}
    @user_email_association = @entry.dig(:content, :associations, :user_email) || {}
    @reporting_manager_hash = @entry.dig(:content, :associations, :reporting_manager) || {}
    @location_hash = @entry.dig(:content, :associations, :location) || {}
    @journey_request_hash = @entry.dig(:content, :associations, :journey_request) || {}
    @show_email = true
    return humanize_state_changes(@action, @entry[:content][:changes] || {})
  end

  def object_name(properties)
    return @entry.dig(:content, :changes, :forgotten)&.[](1) ? full_name_of_forgottern_user : properties[:name]
  end

  def get_color
    # override the method to show forget user (update) to a delete call.
    return 'delete' if @action.eql?('update'.freeze) && @entry.dig(:content, :changes, :forgotten)&.[](1)
    @action
  end

  def action_name
    # override the method to show forget user (update) to a delete call.
    action = (@action.eql?('update'.freeze) && @entry.dig(:content, :changes, :forgotten)&.[](1)) ? 'delete' : @action
    I18n.t("audit_log.transformer.action_type.#{action}")
  end

  private

  def t(key, options)
    I18n.t("audit_log.user.description.#{key}", **options)
  end

  def full_name_of_forgottern_user
    @full_name ||= begin
      first_name_value = @entry.dig(:content, :changes, :first_name)
      last_name_value = @entry.dig(:content, :changes, :last_name)
      last_name_value.present? ? "#{first_name_value[0]} #{last_name_value[0]}" : first_name_value[0]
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

  def email_with_braces
    return @user[:email].present? ? "(#{@user[:email]})" : ""
  end

  def set_creation_mode_and_value
    if @journey_request_hash.present?
      ['journey request', @journey_request_hash[:title]]
    elsif @user[:email].present?
      ['email address', @user[:email]]
    elsif @user[:phone].present?
      ['work phone', @user[:phone]]
    else
      ['mobile phone', @user[:mobile]]
    end
  end

  def humanize_state_changes(action, changes)
    key, requester_key = Account.current.msp_enabled? ? %w(company Contact) : %w(department Requester)
    non_viewable_fields = (!Account.current.old_sandbox?) ? User.current.non_viewable_contact_fields.map(&:name) : []
    case action.to_sym
    when :create
      secondary_emails = @user[:emails] - [@user[:email]]
      sec_email_key_prefix = (secondary_emails.size > 1) ? 'secondary_emails' : 'secondary_email'
      humanized_changes = []
      creation_mode, creation_mode_value = set_creation_mode_and_value
      translation_key = @journey_request_hash.present? ? 'guest_user_creation' : 'creation'
      humanized_changes << t(translation_key, {
          requester_key: requester_key.downcase,
          requester_name: @user[:name],
          creation_mode: creation_mode,
          creation_mode_value: creation_mode_value
      })
      humanized_changes << t('title_create', {
          title: @user[:job_title]
      }) unless @user[:job_title].nil?
      humanized_changes << t('work_phone_create', {
          phone_no: @user[:phone]
      }) unless @user[:phone].nil?
      humanized_changes << t('mobile_phone_create', {
          mobile_no: @user[:mobile]
      }) unless @user[:mobile].nil?
      humanized_changes << t('time_zone_create', {
          time_zone: @user[:time_zone]
      }) unless @user[:time_zone].nil?
      humanized_changes << t('language_create', {
          language: Language.by_code(@user[:language])&.name
      }) unless @user[:language].nil?
      humanized_changes << t("#{sec_email_key_prefix}_create", {
          sec_email: secondary_emails.to_a.join(", ")
      }) if secondary_emails.present?
      humanized_changes << t("#{key}_create", {
          "#{key}": @user[:department_names].to_a.join(", ")
      }) if @user[:department_names].present?
      humanized_changes << t('can_see_tickets_assc_dept_create', {
          msp_string_check: key.pluralize,
          status: @user[:department_head] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      }) unless @user[:department_head].nil?
      humanized_changes << t('can_see_changes_assc_dept_create', {
          msp_string_check: key.pluralize,
          status: @user[:change_department_head] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      }) unless @user[:change_department_head].nil?
      humanized_changes << t('reporting_manager_create', {
          manager_name: "#{@reporting_manager_hash[:first_name]} #{@reporting_manager_hash[:last_name]}".strip
      }) if @reporting_manager_hash.present?
      humanized_changes << t('address_create', {
          address: @user[:address]
      }) unless @user[:address].nil?
      humanized_changes << t('time_format_create', {
          time_format: @user[:time_format].chomp('h') + "-#{I18n.t("date.hour").capitalize}"
      }) unless @user[:time_format].nil?
      humanized_changes << t('mark_as_vip_create', {
          status: @user[:vip_user] ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
      }) unless @user[:vip_user].nil?
      humanized_changes << t('location_create', {
          location: @location_hash[:name]
      }) if @location_hash.present?
      humanized_changes << t('background_info_create', {
          info: @user[:description]
      }) unless @user[:description].nil?
      @user[:custom_fields]&.each do |custom_field|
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
            value: %w(paragraph text phone_number).include?(custom_field[:type]) ? CGI::escapeHTML(value.to_s) : value }))
      end
      humanized_changes.compact
    when :update
      humanized_changes = []
      if changes.dig(:forgotten)&.[](1)
        # special handling for user forgot
        email_with_braces_if_present = changes[:email].present? ? "(#{changes[:email][0]})" : ""
        forget_message = t('forget_user', {
            requester_key: requester_key.downcase,
            user_name: full_name_of_forgottern_user,
            user_email: email_with_braces_if_present
        })
        forget_message.concat(' ').concat(t('journey_association', {
          journey_request_title: @journey_request_hash[:title]
        })) if @journey_request_hash.present?
        humanized_changes << forget_message
      elsif changes.dig(:string_uc04).present?
        parent_name = changes[:parent_name].kind_of?(Array) ? changes[:parent_name][1] : ''
        parent_email_with_braces_if_present = (changes[:parent_email].kind_of?(Array) && changes[:parent_email][1].present?) ? "(#{changes[:parent_email][1]})" : ''
        email_with_braces_if_present = changes[:email].present? ? "(#{changes[:email][0]})" : ""
        humanized_changes << t('merge_requester', {
            requester_key: requester_key.downcase,
            user_name: @user[:name],
            user_email: email_with_braces_if_present,
            to_user_name: parent_name,
            to_user_email: parent_email_with_braces_if_present
        })
      else
        (changes || {}).map do |attribute, state_change|
          case attribute
          when :first_name
            humanized_changes << t('first_name_update', {
                old_first_name: state_change[0],
                new_first_name: state_change[1] })
          when :last_name
            humanized_changes << t('last_name_update', {
                old_last_name: state_change[0],
                new_last_name: state_change[1] })
          when :email
            humanized_changes << t('email_update', {
                old_email: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
                new_email: state_change[1] })
          when :emails
            emails_details = state_change
            emails_add = emails_details[:added]&.join(', ')
            emails_remove = emails_details[:removed]&.join(', ')
            humanized_changes << t('secondary_emails_added', {
                address_string: 'address'.pluralize(emails_details[:added].size),
                user_email: emails_add }) if emails_add.present?
            humanized_changes << t('secondary_emails_removed', {
                address_string: 'address'.pluralize(emails_details[:removed].size),
                user_email: emails_remove }) if emails_remove.present?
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
          when :time_zone
            humanized_changes << t('time_zone_update', {
                old_time_zone: state_change[0],
                new_time_zone: state_change[1] })
          when :language
            humanized_changes << t('language_update', {
                old_language: state_change[0].blank? ? I18n.t("activities.none") : Language.by_code(state_change[0]).name,
                new_language: state_change[1].blank? ? I18n.t("activities.none") : Language.by_code(state_change[1]).name
            })
          when :department
            department_details = @entry.dig(:content, :changes, :department)
            # here department_collection is a lambda function we use it to reduce redundant line
            department_collection = -> (key) { department_details[:"#{key}"].collect { |d| d[:name] }.join(', ') rescue "" }
            department_add = department_collection.call("add")
            department_remove = department_collection.call("remove")
            humanized_changes << t('user_department_association', {
                msp_string_check: key.pluralize(department_details[:add].size),
                departments: department_add }) if department_add.present?
            humanized_changes << t('user_department_disassociation', {
                msp_string_check: key.pluralize(department_details[:remove].size),
                departments: department_remove }) if department_remove.present?
          when :department_head
            # here status_details is a lambda function we use it to reduce redundant line
            status_details = -> (key) { key ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") }
            humanized_changes << t('can_see_tickets_assc_dept_update', {
                msp_string_check: key.pluralize,
                old_status:  status_details.call(state_change[0]),
                new_status:  status_details.call(state_change[1]) })
          when :change_department_head
            # here status_details is a lambda function we use it to reduce redundant line
            status_details = -> (key) { key ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") }
            humanized_changes << t('can_see_changes_assc_dept_update', {
                msp_string_check: key.pluralize,
                old_status:  status_details.call(state_change[0]),
                new_status:  status_details.call(state_change[1]) })
          when :reporting_manager_id
            humanized_changes << t('reporting_manager_update', {
                old_manager: state_change[0].nil? ? I18n.t("activities.none") : (Account.current.users.find_by(id: state_change[0]).presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})"),
                new_manager: state_change[1].nil? ? I18n.t("activities.none") : (Account.current.users.find_by(id: state_change[1]).presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})") })
          when :address
            humanized_changes << t('address_update', {
                old_addr: state_change[0].nil? ? I18n.t("activities.none") : state_change[0],
                new_addr: state_change[1].nil? ? I18n.t("activities.none") : state_change[1] })
          when :vip_user
            humanized_changes << t('mark_as_vip_update', {
                old_status: if state_change[0] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end,
                new_status: if state_change[1] then I18n.t("itil.probe.yes_btn") else I18n.t("itil.probe.no_btn") end })
          when :location_id
            humanized_changes << t('location_update', {
                old_location: state_change[0].nil? ? I18n.t("activities.none") : (Account.current.cmdb_locations.find_by(id: state_change[0])&.name.presence || "(#{I18n.t("common_js_translations.deleted_location")})"),
                new_location: state_change[1].nil? ? I18n.t("activities.none") : (Account.current.cmdb_locations.find_by(id: state_change[1])&.name.presence || "(#{I18n.t("common_js_translations.deleted_location")})") })
          when :description
            humanized_changes << t('background_info_update', {
                old_info: state_change[0].nil?  ? I18n.t("activities.none") : state_change[0],
                new_info: state_change[1].nil?  ? I18n.t("activities.none") : state_change[1]
            })
          when :opt_in_for_analytics, :opt_out_of_analytics
            humanized_changes << Array.wrap(t(attribute, {
                requester_key: requester_key,
                user_name: @user[:name],
            }))
          when :deactivated
            # There can be other changes with deactivation, this should be heading entry
            deactivation_message = t('deactivation', {
                requester_key: requester_key.downcase,
                user_name: @user[:name],
                user_email: email_with_braces
            })
            deactivation_message.concat(' ').concat(t('journey_association', {
              journey_request_title: @journey_request_hash[:title]
            })) if @journey_request_hash.present?
            humanized_changes.insert(0, Array.wrap(deactivation_message))
          when :reactivated
            # There can be other changes with reactivated, this should be heading entry
            humanized_changes.insert(0, Array.wrap(t('reactivation', {
                requester_key: requester_key.downcase,
                user_name: @user[:name],
                user_email: email_with_braces
            })))
          when :blocked
            convert_type = state_change[0] ? 'unblocked' : 'blocked'
            humanized_changes << Array.wrap(t(convert_type, {
                requester_key: requester_key.downcase,
                user_name: @user[:name],
                user_email: email_with_braces
            }))
          when :helpdesk_agent
            # There can be other changes with reactivated, this should be heading entry
            convert_type = state_change[0] ? 'agent_to_requester_conversion' : 'requester_to_agent_conversion'
            humanized_changes.insert(0, Array.wrap(t(convert_type, {
                requester_key: requester_key.downcase,
                user_name: @user[:name],
                user_email: email_with_braces
            })))
          when :assumed_agent
            humanized_changes << t('assumed_agent', {
                original_user: state_change[0],
                assumed_user:  state_change[1]
            })
          when :reverted_agent
            humanized_changes << t('reverted_agent', {
                original_user: state_change[0]
            })
          when :text_uc01
            # last_app_login = [ state_change[0][:user_preferences][:last_app_login_time], state_change[1][:user_preferences][:last_app_login_time] ] rescue []
            time_format_change = [ state_change[0][:user_preferences][:time_format], state_change[1][:user_preferences][:time_format] ] rescue []
            if time_format_change[0] != time_format_change[1]
              humanized_changes << t('time_format_update', {
                  old_time_format: "#{time_format_change[0]&.chomp('h')}-#{I18n.t("date.hour").capitalize}",
                  new_time_format: "#{time_format_change[1]&.chomp('h')}-#{I18n.t("date.hour").capitalize}" })
            end
            # if last_app_login.present? && last_app_login[0] != last_app_login[1]
            #   humanized_changes << t('last_app_login_update', { })
            # else
            #   humanized_changes << t('agent_preferences', { })
            # end
          when :requester_groups
            if state_change[:add].is_a?(Array)
              state_change[:add].map do |group|
                humanized_changes << t('group_association', { requester_name: @user[:name],
                                                              requester_key: requester_key.downcase,
                                                              group_name: group[:name]
                })
              end
            end
            if state_change[:remove].is_a?(Array)
              state_change[:remove].map do |group|
                humanized_changes << t('group_disassociation', { requester_name: @user[:name],
                                                                 requester_key: requester_key.downcase,
                                                                 group_name: group[:name]
                })
              end
            end
          when :custom_fields
            # cf[:column] can be cleaned after 6 months from deployment date
            cf_data = @user[:custom_fields].each_with_object({}) do |cf, hash|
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
              next unless cf.blank? || (column.to_s.include?("cf_") && value[0] != value[1])
              field_name = cf_data["#{cf}"].nil? ? "(#{I18n.t("common_js_translations.deleted_field")})" : cf_data.dig("#{cf}", :label)
              humanized_changes << (is_viewable_field ? t('custom_field_update', {
                field_name: field_name,
                old_info: value[0],
                new_info: value[1]
            }) : t('custom_field_update_pvt_msg', {field_name: field_name}))
            end
          end
        end
      end
      humanized_changes.compact
    end
  end
end
