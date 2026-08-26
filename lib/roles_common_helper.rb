module RolesCommonHelper

    def build_role_form
      form = content_tag( :div)
      section.each do |section|
        group_permission_banner = content_tag(:span, "", class: "empty")
        next unless feature_or_flag_check(section[:feature], section[:flag], section[:flag_absence])
        form += content_tag(:div, { class: "row-fluid margin-bottom", id: section[:id] }) do
          permission_text = label(:agent, :permission, "<h4>#{t('admin.roles.permissions')}</h4>".html_safe)
          warning_text = build_warning(section)
          role_section_container = content_tag(:div, class: "span12 role-section") do
            value = label(:agent, :signature_html, "<b>#{roles_label}</b>".html_safe)
            if section[:children]
              value += process_children(section[:children], section[:id], false)
              unless %w(tickets problems changes releases cmdb solutions contracts workload).include?(section[:id])
                grp_msg = I18n.t("roles.group_permission_msg.#{section[:id]}")
                group_permission_banner = content_tag(:div, "<div class='banner-content'>#{grp_msg}</div>".html_safe, class: "fs-banner info" )
              end
            end
            value
          end
          group_permission_banner + warning_text + role_section_container
        end
      end
      form.html_safe
    end

  def roles_title(section_id)
    key = "admin.roles.privilege.#{section_id}"
    key = ci_type_to_asset_type(key) if section_id.eql?("cmdb")
    t(key).html_safe
  end
  
  def show_scope(module_name)
    content_tag(:div, ("<div class='span12'><h4>#{t('admin.roles.scope')}</h4></div>
          <div class='span10'>
            <ul class='controls' id='#{module_name}_scope'>#{get_content(module_name)}</ul>
          </div>").html_safe, :class => "row-fluid unstyled role-permission", :id => "agent_#{module_name}_permission")
  end

  def get_content(module_name)
    hash = Helpdesk::Roles::SCOPE_HASH[(module_name.eql?(:cmdb) ? :assets : module_name)]
    hash = hash.reject { |scp| scp[:text] == 'agent.spec_group' } unless current_account.advanced_access_control_enabled?
    hash = hash[0..1] if module_name.eql?(:solutions)
    value = ""
    hash.each do |row|
      token = Helpdesk::Roles::PERMISSION_KEYS_BY_TOKEN[row[:scope]]
      module_key = t("header.tabs.#{module_name}");
      translation = t(row[:info_text], module_name: module_key)
      checked = scope_checked?(token) ? "checked = 'checked'" : ""
      mod_name = (module_name == :cmdb ? I18n.t("header.tabs.asset") : module_key)
      if module_name == :solutions
        tooltip_text = t('admin.roles.solutions_tooltip_text')
      else
        tooltip_text = t('admin.roles.tooltip_text', module_name: mod_name)
      end
      value += "<li> 
                    <input #{checked} class='radio scope-radio' value=#{token} name='#{module_name}_scope' type='radio' 
                            id='#{module_name}_scope_#{token}'/> <span class='title-tooltip tooltip' data-original-title='#{tooltip_text}'>#{t(row[:text])}</span>
                    <span class='muted info_data'> #{translation}</span> 
                </li>"
    end
    value.html_safe
  end
  
  def process_children(children, parent, disabled)
    content_tag(:ul, :class => "nested-ul") do
      children.map do |child|
        next if child[:feature] && !current_account.features_included?(child[:feature].to_sym)
        next if child[:flag] && !current_account.send("#{child[:flag]}?")
        next if child[:exclude_for_feature] && current_account.features_included?(child[:exclude_for_feature].to_sym)
        content_tag(:li) do
          element =
            content_tag(:label, :class => "#{child[:dom_type]} #{style(child[:dom_type])}") do
              case child[:dom_type]
              when "check_box", "radio_button"
                build_element(child, parent, disabled)
              when "hidden_field"
                build_hidden(child, parent, disabled)
              end
            end # label
            if child[:children]
              element += process_children(child[:children], child[:id], true) 
            end
            element.html_safe
        end.to_s.html_safe # li
      end.join.html_safe # map
    end.to_s.html_safe #ul
  end

  def scope_checked?(scope)
    value = 2**scope
    (@role.scopes & value) == value
  end

  def plural_without_count(count, singular, plural)
      count == 1 ? singular : plural
  end

  private

  MSP_CHANGE_ROLES = [:view_contacts, :manage_contacts, :assume_contact_identity, :delete_contact,:view_department,:manage_department,:delete_department]
  CI_TYPE_CHANGE_ROLES = [:view_ci, :manage_ci, :delete_ci]

  def build_element(element, parent, disabled)
    privilege = element[:privilege] || element[:id]
    name = (element[:dom_type] == "radio_button") ? "role[privilege_list][#{parent}][]" : "role[privilege_list][]"
    class_name = (element[:dom_type] == "radio_button") ? "privilege_radio" : ""
    
    html = eval "#{element[:dom_type]}_tag('#{name}', '#{privilege}',
    #{check_for_abilities(privilege)}, { :class => '#{parent} #{element[:class]} #{class_name}',
    :id => '#{element[:id]}', :disabled => #{disabled}})" 

    if element[:id].to_sym == :manage_dispatch_rules && Account.current.workflow_feature_enabled?
      key = Account.current.features_included?(:priority_matrix) ? "admin.roles.privilege.manage_workflow_rules_and_priority_matrix" : "admin.roles.privilege.manage_workflow_rules"
    elsif element[:id].to_sym == :manage_users
      key = Account.current.more_than_one_workspace? ? "admin.roles.privilege.manage_workspaces_and_agents" : "admin.roles.privilege.manage_agents_and_groups_and_roles"
    elsif element[:id].to_sym == :manage_email_settings
      key = "admin.roles.privilege.manage_email_settings_esm"
    elsif element[:id].to_sym == :manage_business_calendars_and_sla_policies
      key = "admin.roles.privilege.manage_business_calendars_and_sla_and_ola_policies"
    else
      key = "admin.roles.privilege.#{element[:id]}"
    end

    if CI_TYPE_CHANGE_ROLES.include?(element[:id].to_sym)
      key = t(ci_type_to_asset_type(key))
    elsif MSP_CHANGE_ROLES.include?(element[:id].to_sym)
      key = msp_content_change(key)
    else
      key = t(key)
    end

    if element[:dom_type] == "check_box" 
      key = label_tag(element[:id], key)
    end
      message_info = content_tag(:span, "", :class => "tooltip ficon-info_icon ml7 pr7", :title => t("roles.role_info_message.#{element[:id]}"), "data-toggle" => 'tooltip') if element[:info_message] || element[:show_tooltip]
    "#{html}#{key}#{message_info}".html_safe
  end
  
  def check_for_abilities(priv)
    (priv =~ /^analytics/) ? @role.report_abilities.include?(priv.to_sym) : @role.abilities.include?(priv.to_sym)
  end

  def build_hidden(element, parent, disabled)
    privilege = element[:privilege] || element[:id]
    hidden_field_tag("role[privilege_list][]", privilege, 
          { :class => "#{parent} #{element[:class]}", :id => element[:id],
            :disabled => !(@role.abilities.include?(privilege.to_sym) || !disabled) })
  end

  def workflow_feature_enabled?
    current_account.features_included? :workflow
  end

  def style(dom)
    case dom
    when "check_box"
      "checkbox"
    when "radio_button"
      "radio"
    else
      ""
    end
  end

  # Builds warning banner for Alerts tab. Disabling is handled in UI when needed.
  def build_warning(section)
    return unless section[:id] == 'alerts'
    warning_msg = I18n.t("roles.warnings.#{section[:id]}")
    content_tag(:div, "<div class='banner-content'>#{warning_msg}</div>".html_safe, class: "fs-banner warning")
  end

  def feature_or_flag_check(feature, flag, flag_absence)
    if feature.present?
      current_account.features_included?(feature.to_sym) && (flag_absence.nil? || !current_account.send("#{flag_absence}?"))
    elsif flag.present?
      current_account.send("#{flag}?")
    else
      true
    end
  end
end
