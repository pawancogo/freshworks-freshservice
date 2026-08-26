module Itil::ApprovalHelperMethods

  include DateTimeFormatter
  include Itil::ApiApprovalsConstants

  def approvable_approval_status(approvable)
    current_level_approval = get_level_approvals(approvable)
    approval_type = current_level_approval.empty? ? nil : current_level_approval[0].approval_type
    approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) if approval_type.nil? # for handling old tickets without approval type initialised
    all_approvals = get_active_approvals(current_level_approval)
    get_approval_status(approval_type,all_approvals)
  end

  def get_accessible_approvals_query(params)
    query = String.new('')
    module_access = user_access_to_module?(params[:parent])
    if module_access
      sql_condition = params[:parent].eql?('change') ? Account.current.itil_changes.agent_permission(User.current) : Helpdesk::Ticket.permissible_query(User.current)
      permissible_query = ActiveRecord::Base.send(:sanitize_sql_for_conditions, sql_condition)
    end
    query << " itil_approvals.member_id = #{User.current.id} OR itil_approvals.delegatee_id = #{User.current.id}" if !module_access || permissible_query.present?
    query << " OR (#{permissible_query})" if permissible_query.present?
    query
  end

  def user_access_to_module?(module_name)
    case module_name
    when 'ticket'
      User.current.privilege?(:manage_tickets)
    when 'change'
      User.current.privilege?(:view_changes)
    end
  end

  def get_public_filter_api_approval(params)
    parent_module = MODULE_TO_CLASS_MAPPING[params[:parent]]
    conditions = ['itil_approvals.approvable_type = ? ', parent_module]
    query = get_accessible_approvals_query(params)
    conditions[0] << " AND (#{ActiveRecord::Base.sanitize_sql_for_conditions(query)})" if query.present?
    INPUT_FIELDS_TO_DB_COLUMNS_MAPPING.each do |key, value|
      next if params[key].nil?
      input_param_val = get_filter_param_value(key)
      conditions[0] << " AND itil_approvals.#{value} = ? " # adding api input params to query
      conditions << input_param_val
    end
    account.approvals.joins(Itil::Approval::TABLE_NAMES_BY_CLASS[parent_module].to_sym).where(conditions)
  end

  def self.check_approval_status_for_ticket(approvable)
    if !approvable.approval_status.nil? && !approvable.approval_requested?
      return :anyone  if approvable.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
      return :majority if approvable.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:majority)
      return :first_responder if approvable.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
    else
      return :everyone
    end
  end

  def get_approver_response_details(approvable, approval=nil)
    return if approvable.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested]
    approval = get_level_approvals(approvable)[0] if approval.nil?
    return if approval.nil?
    approvals_to_be_checked = nth_level_active_approvals(approvable, approval.level_id)
    return if approvals_to_be_checked.empty?
    case Itil::Approval::APPROVAL_TYPES_BY_KEY[approval.approval_type]
      when :anyone
        get_first_approver_details(approvals_to_be_checked, :approved)
      when :majority
        get_last_approver_details(approvals_to_be_checked, approvable)
      when :everyone
        get_first_approver_details(approvals_to_be_checked, :rejected)
      when :first_responder
        get_first_approver_details(approvals_to_be_checked, :approved_rejected)
      end
  end

  def find_approver_details(approvable)
    approvals = approvable.approvals.includes([{member: :avatar}, :user, :delegatee]).order(:id)
    approvals.each_with_object({}) { |approval, hash| 
        hash[approval.level_id] ||= []
        hash[approval.level_id] << approval 
    }   
  end

  def find_approver_details_for_approval(approval, approvable)
    if approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] 
        @first_response = @last_response = approval if @first_response.nil? || @last_response.nil?
        @first_response = approval if approval.updated_at < @first_response.updated_at
        @last_response = approval if approval.updated_at > @last_response.updated_at
    elsif approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
        @last_response = approval if @last_response.nil?
        @last_response = approval if approval.updated_at > @last_response.updated_at
    else
        get_approver_response_details(approvable, approval)
    end
  end

  def find_approver_details_hash_for_approval(approval, approvable)
    find_approver_details_for_approval(approval, approvable)
    {first_response: @first_response,
     last_response: @last_response,
     response_time: @response_time,
     first_responder: @first_responder, }
  end

  def approver_details_for_approval(approval, approvable)
    find_approver_details_for_approval(approval, approvable)
    {
      response_time: @response_date_time,
      first_responder: @first_responder
    }
  end

  def triggerable_approval_level(approvable)
    defined?(@current_level_approval) ? @current_level_approval : @current_level_approval = approvable.approval_level
    triggerable_approval_level = (@current_level_approval.zero?) ? 1 : @current_level_approval
    if approvable.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] || approvable.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
        triggerable_approval_level += 1
    end
    triggerable_approval_level
  end

  def get_active_approvals(approvals)
    approvals.select{|app| app.approval_status != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]}
  end

  def get_all_approvals(approvals)
    nth_level_approvers = Hash.new
    approved_rejected = []
    cancelled = []
    requested = []
    peer_responded = []
    approvals.each do |app|
      case app.approval_status
        when Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
          approved_rejected << app
        when Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
          cancelled << app
        when Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
          requested << app
        when Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]
          peer_responded << app
      end
    end
    nth_level_approvers["approved_rejected"] = reverse_sort(approved_rejected)
    nth_level_approvers["cancelled"] = reverse_sort(cancelled)
    nth_level_approvers["requested"] = reverse_sort(requested)
    nth_level_approvers["peer_responded"] = reverse_sort(peer_responded)
    nth_level_approvers
  end

  def get_approver_details_for_sr(tkt)
    if Account.current.approvals_writes_to_service?
      approvals_resp = approval_resp_from_service(tkt)
      return unless approvals_resp.success?

      current_level_approvals = Approval::Record::List.call(response: approvals_resp.response[:approvals])
    else
      current_level_approvals = get_level_approvals(tkt, nil, true)
    end
    nth_level_approvers = get_all_approvals(current_level_approvals)
    (nth_level_approvers["approved_rejected"] | nth_level_approvers["peer_responded"] | nth_level_approvers["requested"] | nth_level_approvers["cancelled"])
  end

  def reverse_sort (approvals_list)
    approvals_list.sort_by { |approval| approval.updated_at }.reverse
  end

  def approval_resp_from_service(tkt)
    @approvals_resp ||= ::Approval::ApprovalActionService.call(parent_obj: tkt, action: :support_detail_approvals)
  end

  def get_member_info_v2(approvals)
    member_details = Hash.new
    Array(approvals).each do |approval|
      member = approval.member
      member_details[member.id] = {
        name: member.name,
        avatar_url: member.avatar_url_with_expiry(:thumb, '')
      }

      delegatee = approval.delegatee
      if delegatee && !member_details.key?(delegatee.id)
        member_details[delegatee.id] = {
          name: delegatee.name,
          avatar_url: delegatee.avatar_url_with_expiry(:thumb, '')
        }
      end
    end
    member_details
  end

  def get_approver_details_v2(tkt)
    approvals = get_approver_details_for_sr(tkt)
    return if approvals.nil?
    chain_details = approval_chain_details(tkt)
    status_id = (chain_details.is_a?(Hash) && chain_details[:status]) || tkt.approval_status
    {
      approvals: approvals,
      status_id: status_id,
      member_details:  get_member_info_v2(approvals),
      chain_details: chain_details
    }
  end

  def approval_chain_details(tkt)
    approvals_resp = approval_resp_from_service(tkt)
    return {} unless approvals_resp.success?
    chain_details = approvals_resp.response[:meta][:chain_details]
    chain_details[:response_details][:response_time] = Time.zone.parse(chain_details[:response_details][:response_time]) if chain_details[:response_details][:response_time]
    chain_details[:approval_groups].each do |group|
      group[:response_details][:response_time] = Time.zone.parse(group[:response_details][:response_time]) if group[:response_details][:response_time]
    end
   chain_details
  end

  def get_level_approvals(approvable, level_id = nil, preload_member = false)
    approvals = approvable.approvals
    # reloading approvals as type isn't cascading 
    approvals.reload unless RequestStore[:do_not_reload_approvals_from_wf]
    ActiveRecord::Associations::Preloader.new(records: Array(approvals), associations: [member: :avatar]).call if preload_member == true
    level_id = approvals.max_by(&:level_id).level_id unless level_id
    approvals.select { |app| app.level_id == level_id }
  end

  %w(approval_status approval_type).each { |mod|
    define_method("find_#{mod}") do |approvable|
      latest_approvals = get_level_approvals(approvable)
      latest_approvals[0].send("#{mod}")
    end
  }

  def get_majority_count(approvals_count)
    approvals_count/2 + 1
  end

  def approval_by_everyone(all_approvals)
    if all_approvals.include?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      status =  Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
    elsif all_approvals.include?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    else
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end
    status
  end

  def approval_by_anyone(all_approvals)
    if all_approvals.include?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] 
    elsif all_approvals.uniq.size == 1 && all_approvals.uniq[0] == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
    else
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end
    status
  end

  def approval_by_first_response(all_approvals_list)
    first_response_status = approved_rejected_approvals(all_approvals_list).min_by(&:updated_at)
    return first_response_status.present? ? first_response_status.approval_status : Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
  end

  def approval_by_majority(all_approvals)
    majority = all_approvals.count/2 + 1
    approved_count = all_approvals.count(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
    rejected_count = all_approvals.count(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
    if approved_count >= majority
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] 
    elsif (rejected_count >= majority) || (approved_count + rejected_count == all_approvals.size)
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
    else
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end
    status
  end

  def get_approval_status(approval_type,all_approvals)
    if all_approvals.empty?
      status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
    else
      status_list = all_approvals.map(&:approval_status)
      case Itil::Approval::APPROVAL_TYPES_BY_KEY[approval_type]
      when :anyone
        status = approval_by_anyone(status_list)
      when :majority
        status = approval_by_majority(status_list)
      when :first_responder
        status = approval_by_first_response(all_approvals)
      else
        status = approval_by_everyone(status_list)
      end
    end
    status
  end

  def build_approval_section(approvable, for_print, partial)
    html = ''
    @current_level_approval = approvable.approval_level
    find_approver_details(approvable).each do |level, approvals|
      approve = approvals[0]
      approval_type = approve.approval_type.nil? ? Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) : approve.approval_type
      non_cancelled = approvals.count{|app| app.approval_status != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }  
      approval_note = approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)  ? "can_approve_reject" : "has_to_approve_note" 

      approval_type_note = Itil::Approval.translate_approval_type_name(approve.approval_type)
      if non_cancelled <=1
        approval_type_note = t('itil.ticket.approvals.following')
      elsif approve.approval_type.nil?
        approval_type_note = Itil::Approval.translate_approval_type_name(Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone))
      elsif approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
        approval_type_note = t('itil.ticket.approvals.altest_one')
      elsif approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
        approval_type_note = t('itil.ticket.approvals.first_responders')
      end

      html += "<div id='approval_level_#{level}' data-level='#{level}' data-levelcount=#{non_cancelled} class='approval_level'>"
      if for_print
        html += "<h2 class='topic3-size'> #{t("itil.ticket.approvals.#{approval_note}", approval_type: approval_type_note)} </h2>"
      else
        ele_id = approvable.is_a?(Itil::Change) ? 'change_approval_type' : 'ticket_approval_type'
        html += "<div id='#{ele_id}_note'><label for='approved_by' id='#{ele_id}'> #{I18n.t("itil.ticket.approvals.#{approval_note}", approval_type: approval_type_note)} </label></div>"
      end
      approvals.each do |approval|
        approval.approval_type = approval_type
        find_approver_details_for_approval(approval, approvable)
        if for_print
          html += "<div class='bd-bt-dash last-child-bd clear'> 
                      <div class='approval_name pd-tp-10'>  <span> #{approval.member.name} </span>  </div> 
                      <div class='pd-tp-10'>  #{render :partial => partial, :locals => { :approval => approval, :print => true }}  </div> 
                   </div>"
        else
          html += "<div class='member-approval' id='approval_#{approval.id}'> #{render :partial => partial, :locals => { :approval => approval }} </div>"
        end
      end
      html += "</div>"
    end
    html
  end

  def get_nth_level_approval_status(approvable, level_id)
    approvals = nth_level_active_approvals(approvable, level_id)
    approval_type = approvals[0].approval_type
    get_approval_status(approval_type, approvals)
  end

  def nth_level_active_approvals(approvable, level_id)
    approvable.approvals.select{|approval| (approval.level_id == level_id && approval.approval_status != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) }
  end

  def active_approvals_lt_eq_to_level_id(approvable, level_id)
    approvable.approvals.active_approvals.level_less_than_eq_to(level_id).newest
  end

  private
    def get_first_approver_details(approvals, type)
      @first_response = send("#{type}_approvals", approvals).min_by(&:updated_at)
      return if @first_response.nil?
      @first_responder = @first_response.remark.last[3] ? get_delegatee_name(@first_response.remark.last[3][:delegatee_id]) : @first_response.member.name
      @response_time = formated_date(@first_response.updated_at)
      @response_date_time = @first_response.updated_at
    end

    def get_last_approver_details(approvals, approvable)    
      approval_type = approvals[0].approval_type
      approval_status = get_approval_status(approval_type, approvals)
      approval_list = approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]) ? approved_approvals(approvals) : rejected_approvals(approvals)
      @last_response = approval_list.max_by(&:updated_at)
      @response_time = formated_date(@last_response.updated_at) if !@last_response.nil?
      @response_date_time = @last_response.updated_at if !@last_response.nil?
    end

    def approved_approvals(all_approvals)
      all_approvals.select{|app| app.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]}
    end

    def rejected_approvals(all_approvals)
      all_approvals.select{|app| app.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]}
    end

    def approved_rejected_approvals(all_approvals)
      all_approvals.select{|app| app.approval_status.in?(Itil::Approval::APPROVED_OR_REJECTED)}
    end

    def approval_choices
      Hash[Itil::Approval::APPROVAL_TYPES.map { |i| [ i[2], Itil::Approval.translate_approval_type_name(i[2])] }].invert.to_a
    end

    def get_delegatee_name delegatee_id
      @first_response.delegatee.try(:name) || Account.current.all_users.select("name").where('id = ?', delegatee_id).first.try(:name)
    end

  def handle_approval(members_list, approval_type)
    members = []
    member_emails = []
    approval_list = []
    @next_approval_level = triggerable_approval_level(@item)

    existing_approvals = @item.approvals.nth_level(@next_approval_level)
    approval_type = existing_approvals.empty? ? Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) : existing_approvals.first.approval_type if approval_type.zero?

    current_account.users.where(id: members_list).select("id, name, email, #{User.last_name}").each do |member|
      members << member.name
      member_emails << member.email
      approval_list << create_approval(member.id, approval_type)
    end
    old_approvals = existing_approvals - (approval_list.compact)
    if !old_approvals.empty? && approval_type != old_approvals.first.approval_type
      # handling this way as approval_type changes the updated_at value of the approved approvals and peer responsed approvals show wrong approved time
      old_approvals.each do |app|
        app.update_column(:approval_type, approval_type)
        app.push_to_central
        new_status = approvable_approval_status(@item)
        @item.set_approval_status(new_status, app) if new_status != @item.approval_status
      end
    end

    @item.add_approvers_to_cc(member_emails)
    @item.update_columns(cc_email: @item.cc_email) if @item.class.column_names.include?('cc_email')
    members
  end

  def create_approval(member_id, approval_type)
    begin
      approval = @item.approvals.where(member_id: member_id, level_id: @next_approval_level).first
      defined?(@curr_approval_type) ? @curr_approval_type : @curr_approval_type = approval.approval_type unless approval.nil?
      @curr_approval_type = @item.approval_type if @curr_approval_type.nil? && @next_approval_level == @current_level_approval
      approval = @item.approvals.build(member_id: member_id, level_id: @next_approval_level) if approval.nil? || (approval.level_id != @next_approval_level)
      approval.user_id = current_user.id
      approval.email_content = params[:approval][:email_content] unless params[:approval].blank?
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      approval.approval_type = approval_type
      approval.save!
      approval
    rescue => e
      NewRelic::Agent.notice_error(e)
      return nil
    end
  end

  def sr_approval(params)
    notified_approvers = params[:approval][:notified_to].map(&:to_i)
    notified_approvers.delete(current_user.id) if !( privilege?(:view_admin) && privilege?(:admin_tasks) ) && notified_approvers.include?(current_user.id) && current_account.block_self_approvals?
    render_base_error(400, 'Approvers List Empty/Self Approvals Blocked') and return if notified_approvers.empty?
    members = handle_approval(notified_approvers, params[:approval][:approval_type].to_i)
    Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit, EmailNotification::SUBMIT_CHANGE_TO_CAB, @item, members) if @item.class.name.eql?('Itil::Change') && @item.owner
    @item.remove_instance_variable(:@approval_level)
    @item.reload
    get_approver_response_details(@item)
  end

  def get_approval_content
    begin
      approval_content = load_approval_content
      approval_content.transform_values! { |val| Helpdesk::HtmlSanitizer.clean(val) }
    rescue Aws::S3::Errors::NoSuchKey => err
      process_aws_error(err)
    rescue => ex
      Rails.logger.error("Exception occurred #{ex.message}")
      # { content: I18n.t("support.employee_onboarding.index.something_went_wrong") }
      {content: I18n.t("support.employee_onboarding.index.something_went_wrong"), status: 500}
    end
  end

  # rubocop:disable Rails/HelperInstanceVariable, Cop/CopDisableFinder
  def load_approval_content
    JSON.load(CloudAdapter::Storage.read(@approval.file_name, S3_CONFIG[:bucket]))
  end
  # rubocop:enable Rails/HelperInstanceVariable, Cop/CopDisableFinder

  # rubocop:disable Rails/HelperInstanceVariable, Rails/PluralizationGrammar
  def process_aws_error(err)
    Rails.logger.error("Approval key does not exist #{err.message}")

    if ((Time.now.utc - @approval.created_at.utc) / 1.minutes < 3) && notification_enabled?(@approval)
      {content: I18n.t('itil.ticket.approvals.content_progress_msg'), content_type: 'content_in_progress'}
    else
      {content: I18n.t('itil.ticket.approvals.content_unavailable')}
    end
  end

  # rubocop:enable Rails/HelperInstanceVariable, Rails/PluralizationGrammar
  def notification_enabled?(approval)
    notify_type = Approval::Utils.get_approval_notification_type(approval.approvable)
    notification = approval.workspace.email_notifications.find_by(notification_type: notify_type)
    notification.agent_notification?
  end
end
