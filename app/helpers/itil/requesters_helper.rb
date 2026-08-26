module Itil::RequestersHelper

	# include ::Ticket::TicketsHelperMethods
	include Cmdb::LocationsHelper
	include ContactsHelper

  REQUESTER_TABS_LIST = [:all, :vip_user, :verified, :unverified, :deleted, :blocked]

  def from_path
    :itil_requester
  end

  def back_url
    %(<a href="/itil/requesters">#{msp_content_change('itil.requesters.back_to_requesters')}</a>)
  end

  def get_user_departments(departments)
  	dep = []
    departments.each do |d|
       dep << ["{id:#{d.id}, name:'#{escape_javascript(d.name)}'}"]
    end
    dep.join(',')
  end

  def activation_link(requester)
    return if !privilege?(:manage_contacts) || requester.active? || !requester.alive? || requester.email.blank?

    link_to(t('contacts.send_activation'), '',  :class => "send-activation pull-left",
          "data-url" => send_invite_activation_path(requester),
          "data-loading-text" => t('admin.getting_started.index.next_please_wait'),
          "data-complete-text" => "<i class='icon-ok'></i><b class='sent-text'>#{t('users.activations.activation_sent')}</b>")
  end

  def edit_link(requester)
    link_to("<i class='ficon-edit'></i>".html_safe, edit_itil_requester_path(requester), class: "btn btn-mini edit_requester tooltip", 'data-pjax': "#body-container", title: t('edit'), data: { pjax: "#body-container", placement: "above", offset: "-7" }) if privilege?(:manage_contacts) && (requester.alive? || requester.deleted)
  end

  def delete_link(requester)
    return unless privilege?(:delete_contact)
    output = link_to("<i class='ficon-delete'></i>".html_safe, itil_requester_path(requester), :method => 'delete', :class => "btn btn-mini hide", :id => "user_id_"+requester.id.to_s)
    # TODO [CLEANUP_CLASSIC_UI]: Remove data-width from rel="freshdialog" below
    output << %(
          <a href="#user-deletion-confirmation" 
              rel="freshdialog"
              class="btn btn-mini delete_user_btn delete_requester" 
              title="#{msp_content_change('contacts.delete_contact')}" 
              data-user="#{requester.id}"
              data-submit-label="#{t('general.confirm')}"
              data-width="400px"
              data-classes="modal-small"
              data-close-on-submit="true"
              data-close-label="#{t('general.cancel')}" 
              data-destroy-on-close="false"
              >
            <i class='ficon-delete'></i>
          </a>).html_safe
    output   
  end

  def requester_list_tabs
    state = params[:state] || cookies[:contacts_sort] || 'all'
    REQUESTER_TABS_LIST.each_with_index.map do |tab, _index|
      is_active = (state == tab.to_s)
      content_tag(:li, class: is_active ? 'active' : '') do
        link_to(
          (t("contacts.status.#{tab}") +
           "<span class='agent-list-count hide' id='#{tab}-count'> </span>" +
           "<div class='active-indicator'></div>" ).html_safe,
          { state: tab.to_s, letter: params[:letter] },
          title: msp_content_change("contacts.status_title.#{tab}")
        )
      end.to_s
    end.join.html_safe
  end

  def get_mandatory_requester_field(field_name)
    field_required = current_account.contact_form.agent_required_contact_fields.detect { |contact_field| contact_field.name == field_name}
    [field_required] unless field_required.nil?
  end

  def can_edit?(user)
    !user.deactivated_requester?
  end

  def convert_requester_label
    if Account.current.business_agent_type_addon?
      [I18n.t('contacts.convert_fulltime_esm'), I18n.t('contacts.convert_occasional_esm')]
    else
      [I18n.t('contacts.convert_fulltime'), I18n.t('contacts.convert_occasional')]
    end
  end

  def requester_pm_license_users_redis_key
    Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id }
  end

  def requester_pm_licenses_left
    used_license_count = BaseRedis.smembers(requester_pm_license_users_redis_key).length
    total_license = requester_pm_total_licenses
    (total_license <= used_license_count) ? 0 : total_license - used_license_count
  end

  def requester_pm_total_licenses
    @total_req_pm_license ||= current_account.subscription.requester_pm_total_licenses.to_i
  end

  def requesters_with_active_pm_license
    user_list = []
    user_id_list = BaseRedis.smembers(requester_pm_license_users_redis_key)
    requesters = current_account.users.where(id: user_id_list)
    requesters.find_each do |requester|
      if requester.id == current_user.id
        user_list.unshift(requester) # puts the current user on top of list
      else
        user_list << requester
      end
    end
    return user_list
  end

  def selected_work_schedule(user)
    user.work_schedule_id || current_account.default_work_schedule.id
  end

  def check_user_is_in_org(target_users, source_user_email)
    non_fs_usr_emls = []
    target_users.each do |user|
      next if user.email.blank?
      acct_mappings = Freshid::V2::Models::Account.user_accounts_by_email(user.email)
      product_ids = acct_mappings[:accounts].map { |account| account[:product_id] }
      product_ids.delete(FRESHID_V2_PRODUCT_ID)
      non_fs_usr_emls << user.email unless product_ids&.empty?
    end
    child_user_emails = target_users.map(&:email)
    child_user_emails.reject!(&:blank?)
    response = check_user_is_agent_in_fs(child_user_emails, source_user_email)
    { non_fs_user_emails: non_fs_usr_emls, agent_emails: response[:agent_emails], source_user_not_present: response[:source_user_not_present], deactivated_users: response[:deactivated_users] }
  end

  def check_user_is_agent_in_fs(target_user_emails, source_user_email)
    current_account_id = Account.current.id
    agent_emails = []
    source_user_not_present = false
    deactivated_users = []
    begin
      Organisation.current.account_ids.each do |account_id|
        begin
          Sharding.select_shard_of(account_id) do
            Sharding.run_on_replica do
              account = Account.fetch_by_id(account_id).make_current
              next if current_account_id == account.id
              response = validate_parent_and_child_users(account, source_user_email, target_user_emails)
              source_user_not_present = response[:source_user_not_present] unless source_user_not_present
              agent_emails += response[:agent_emails]
              deactivated_users += response[:deactivated_users]
            end
          end
        rescue => e
          Rails.logger.info "Error while validating accounts >>> #{e.inspect}"
        ensure
          Account.reset_current
        end
      end
    rescue => err
      Rails.logger.info "Error while fetching accounts >>> #{err.inspect}"
    ensure
      Account.fetch_by_id(current_account_id).make_current
    end
    agent_emails.uniq!
    deactivated_users.uniq!
    { agent_emails: agent_emails, source_user_not_present: source_user_not_present, deactivated_users:  deactivated_users }
  end

  def validate_parent_and_child_users(account, source_user_email, target_user_emails)
    agent_emails = []
    source_user_not_present = false
    deactivated_users = []
    child_users = account.all_users.where(email: target_user_emails)
    if child_users.present?
      source_user = account.all_users.find_by('email = ?', source_user_email)
      if source_user.nil?
        source_user_not_present = true
      elsif source_user.agent?
        agent_emails << source_user.email
      elsif source_user.deleted?
        deactivated_users << source_user.email
      end
    end
    child_users.each do |child_user|
      if child_user.agent?
        agent_emails << child_user.email
      elsif child_user.deleted?
        deactivated_users << child_user.email
      end
    end
    { source_user_not_present: source_user_not_present, agent_emails: agent_emails, deactivated_users: deactivated_users }
  end

  def validate_user_aliases(user)
    alias_taken_emls = []
    user.user_emails.each do |usr_email|
      response = Freshid::V2::Models::User.find_by_alias(usr_email.email)
      alias_taken_emls << usr_email.email if response && response.email != user.primary_email&.email
    end
    alias_taken_emls
  end
end
