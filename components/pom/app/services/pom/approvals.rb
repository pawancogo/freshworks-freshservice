# frozen_string_literal: true
class Pom::Approvals < ApplicationService
  include Itil::ApprovalHelperMethods

  def initialize(po_item, pdf)
    @item = po_item
    @po_form = Account.current.purchase_order_form
    @is_pdf = pdf
    @approval_info = []
  end

  def call
    return @approval_info if approval_not_selected?
    approval_details
  end

  private

  def approval_details
    po_approver_details = @item.find_approver_details(@item)
    last_level = po_approver_details.count if @is_pdf
    po_approver_details.each do |level, approvals|
      next if @is_pdf && show_latest_approval? && level < last_level
      level_info = {}
      approve = approvals[0]
      level_info[:approvals] = []
      non_cancelled = approvals.count { |app| !cancelled?(app.approval_status) }
      level_info[:approval_type] = approve.approval_type || Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      level_info[:approval_status] = (non_cancelled > 0) ? @item.get_nth_level_approval_status(@item, level) : Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
      @is_pdf ? pdf_approval_details(level_info, approvals) : full_approval_details(level_info, approve, non_cancelled, level, approvals)
      @approval_info << level_info
    end
    @approval_info
  end

  def pdf_approval_details(level_info, approvals)
    level_info[:last_modified_time] = last_modified(approvals) if approved?(level_info[:approval_status]) || rejected?(level_info[:approval_status])
    level_info[:approval_status_name] = I18n.t("itil.approvals.statuses.#{ ( Itil::Approval::APPROVAL_NAMES_BY_KEY[level_info[:approval_status]].to_s == 'requested' ) ? 'pending_approval' : Itil::Approval::APPROVAL_NAMES_BY_KEY[level_info[:approval_status]].to_s }")
    level_info[:approvals] = level_approvals_for_pdf(level_info[:approval_status], level_info[:approval_type], approvals)
  end

  def full_approval_details(level_info, approve, non_cancelled, level, approvals)
    approval_note = (approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)) ? 'can_approve_reject' : 'has_to_approve_note'
    approval_type_note = Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[approve.approval_type]
    if non_cancelled <= 1
      approval_type_note = 'following'
    elsif approve.approval_type.nil?
      approval_type_note = Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)]
    elsif approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
      approval_type_note = 'altest_one'
    elsif approve.approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
      approval_type_note = 'first_responders'
    end
    level_info[:approval_note] = "itil.ticket.approvals.#{approval_note}"
    level_info[:approval_type_note] = approval_type_note
    level_info[:non_cancelled] = non_cancelled
    level_info[:level] = level
    level_info[:approvals] = level_approvals(approvals)
  end

  def level_approvals_for_pdf(approval_status, approval_type, approvals)
    approvals_arr = []
    level_approvals(approvals).each do |approval|
      approvals_arr << approval_response(approval_status, approval_type, approval)
    end
    approvals_arr
  end

  def level_approvals(approvals)
    Pom::ApprovalBlueprint.render_as_hash(approvals, {view: :approval_index, approvable: @item})
  end

  def last_modified(approvals)
    last_modified_time_array = []
    approvals.each { |approval| last_modified_time_array << approval.updated_at }
    formated_date(last_modified_time_array.sort.last)
  end

  def approval_response(approval_status, approval_type, approval_obj)
    approval_obj_status = approval_obj[:approval_status][:name]
    if peer_responded?(approval_status, approval_obj_status)
      icon = Pom::Constant::APPROVAL_ICONS[Itil::Approval::APPROVAL_NAMES_BY_KEY[approval_status]]
      message = approval_message(approval_status, approval_type, approval_obj)
      remarks = nil
    else
      icon = Pom::Constant::APPROVAL_ICONS[approval_obj_status.to_sym] ? Pom::Constant::APPROVAL_ICONS[approval_obj_status.to_sym] : ''
      message = I18n.t("portal.pending_approvals_list.#{approval_obj_status}_on", responded_at: formated_date(approval_obj[:updated_at]))
      remarks = approval_obj[:latest_remark]
    end
    { icon: "data:image/svg+xml;base64,#{Base64.encode64(File.read(icon)).gsub("\n", "")}", name: approval_obj[:member][:member_name], message: message, remarks: remarks }
  end

  def approval_message(approval_status, approval_type, approval_obj)
    status_text = '';
    first_responder = approval_obj[:response_details][:first_responder]
    response_time = approval_obj[:response_details][:response_time]
    if approved?(approval_status)
      status_text = ( Pom::Constant::APPROVAL_TYPES[approval_type][:key] == 'majority' ) ? 'approved_by_majority' : 'already_approved';
    else
      status_text = ( Pom::Constant::APPROVAL_TYPES[approval_type][:key] == 'majority' ) ? 'rejected_by_majority' : 'already_rejected';
    end
    I18n.t("portal.pending_approvals_list.#{status_text}", user: first_responder, responded_at: response_time)
  end

  def approval_not_selected?
    @is_pdf && @po_form.form_options[:show_approval_in_pdf].blank?
  end

  def show_latest_approval?
    @po_form.form_options[:show_approval_in_pdf] == 'latest'
  end

  def peer_responded?(approval_status, approval_obj_status)
    ( !requested?(approval_status) && !cancelled?(approval_status) ) && ( !approved?(approval_obj_status) && !rejected?(approval_obj_status) && !cancelled?(approval_obj_status) )
  end

  def approved?(status)
    ( status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] ) || ( status == Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:approved] )
  end

  def rejected?(status)
    ( status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] ) || ( status == Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:rejected] )
  end

  def requested?(status)
    ( status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] ) || ( status == Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:requested] )
  end

  def cancelled?(status)
    ( status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] ) || ( status == Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:cancelled] )
  end
end
