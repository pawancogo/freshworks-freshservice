module Itil::MultiplePortalsHelper
  include Freshid::ControllerMethods

  NOTIFICATION_TYPES = [EmailNotification::PORTAL_ACCESS_MODIFIED, EmailNotification::PORTAL_ACCESS_REMOVED].freeze
  def choices_not_having_portal
    current_account.departments.includes(:portal).select("id,name").to_a.delete_if{|e| e.portal.present?}.collect {|e| [e.name, e.id] }
  end

  def department_option_for_portal
    [@multiple_portal.department.name,@multiple_portal.department.id] if @multiple_portal.id && @multiple_portal.department
  end

  def department_field
    render :partial => "department_fields"
  end

  def portal_name_field(portal)
    help_text = new_multiple_portals_ui? ? t('admin.products.portal.portal_name_helptext') : msp_content_change('admin.products.portal.portal_name_info')
    content = "<div class=\"control-group\">"
    content += content_tag(:label, (t('admin.products.portal.portal_name') + "<span class='required_star'>*</span>").html_safe, :class => "control-label") 
    content += "<div class=\"controls\">"
    content += portal.text_field :name, class: "text auto required #{'disabled' if current_account.freshid_v2_sso_migration? || current_account.freshid_v2_silent_migration_in_progress?}", size: "50"
    content += content_tag(:div, help_text, class: "info-data")
    content += "</div>"
    content += "</div>"

    content.html_safe
  end
    
  def feature_radio_button(features, options={})
    content_tag('div', :class => "multiple_radio") do
      op = ""
      group = (features.keys - [:default]).first
      selected = applicable_feature(features)
      features.each do |feature, label|
        op << content_tag(:span, radio_btn_for(feature, group, label, selected), options)
      end
      op.html_safe
    end
  end

  def applicable_feature(features)
    features.keys.reverse.each do |feature|
      return feature if feature != :default && current_account.features_included?(feature)
    end
    :default
  end

  def radio_btn_for(feature, group, label, selected)
    op = []
    op << radio_button("feature", "select", feature.eql?(:default) ? 0 : 1, radio_btn_options(feature, group, selected))
    op << label_for(label, "account_features_#{feature}_#{group}")
    op.join('').html_safe
  end

  def radio_btn_options(feature, group, selected)
    {
      :id => "account_features_#{feature}_#{group}",
      :name => "account[features][#{group}]",
      :checked => feature.eql?(selected)
    }
  end
  
  def label_for(label, id)
    unless label.is_a?(Array)
      content_tag(:label, label, :for => id)
    else
      (content_tag(:label, label[0], :for => id) + content_tag(:div, label[1], :class => "muted ml17 mb10")).html_safe
    end
  end

  def get_req_group_map
    current_account.requester_groups.select("id, name").map { |groups| [CGI.unescapeHTML(groups.name), groups.id] }
  end

  def new_multiple_portals_ui?
    current_account.mee_multiple_portals_erm?
  end

  def get_portal_workspaces(portal)
    return [] unless defined?(portal)
    workspaces = portal.id ? portal.workspaces : current_account.workspaces.where(display_id: portal.workspace_shared_settings&.map(&:workspace_id))
    WorkspaceBlueprint.render_as_hash(workspaces.any? ? workspaces.with_notification_types(NOTIFICATION_TYPES) : workspaces, {view: :workspace_portal_view})
  end

  def default_portal_settings
    {
      logo: '',
      fav_icon: '',
      tab_color: '#12344D',
      modern_tab_color: '#2362D9',
      apply_dew_color: true,
      logo_link: '',
      contact_info: '',
      logo_default_url: WorkspaceStrategies::Helpers::Portal.fetch(:cdn_logo_url),
      fav_icon_default_url: WorkspaceStrategies::Helpers::Portal.fetch(:cdn_favicon_url)
    }
  end

  def va_portal_active_users
    portal_config = current_portal.va_testing_config
    return [] if portal_config.blank?
    current_account.users.where(id: portal_config.dig(:testing_group, :users) || [])
                          .pluck(:id, :name, :last_name, :email)
                          .map { |id, name, last_name, email| { id: id, name: "#{name} #{last_name.to_s}".strip, email: email } }
  end
end
