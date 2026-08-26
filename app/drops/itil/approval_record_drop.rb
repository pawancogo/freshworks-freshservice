# frozen_string_literal: true

module Itil
  class ApprovalRecordDrop < BaseDrop
    include Rails.application.routes.url_helpers

    APPROVAL_COMMENTS_HEADERS = %w[cmdb.contract.approver filter_options.approval_status
                                   itil.approvals.remarks.remark].freeze
    APPROVAL_COMMENTS_NEW_HEADERS = %w[cmdb.contract.approver itil.email_notifications.placeholders.approval_group filter_options.approval_status
                                   itil.approvals.remarks.remark].freeze

    APPROVAL_STATUS_COLOR_CODES = {
      approved: '#75C484',
      rejected: '#F65050'
    }.freeze

    def delegatee_url
      return @source.public_url unless Account.current&.multiple_portals_itsm_enabled?

      host, protocol = resolved_host_and_protocol(
        workspace: @source.approvable.try(:workspace),
        fallback_host: @source.approvable.try(:portal_host),
        fallback_protocol: @source.account.url_protocol
      )
      @source.public_url(host, protocol)
    end

    def portal_url
      return @source.public_url unless Account.current&.multiple_portals_itsm_enabled?

      host, protocol = resolved_host_and_protocol(
        workspace: @source.approvable.try(:workspace),
        fallback_host: @source.approvable.try(:portal_host),
        fallback_protocol: @source.account.url_protocol
      )
      @source.public_url(host, protocol)
    end

    def auth_url
      return @source.auth_url unless Account.current&.multiple_portals_itsm_enabled?

      host, protocol = resolved_host_and_protocol(
        workspace: @source.approvable.try(:workspace),
        fallback_host: @source.approvable.try(:portal_host),
        fallback_protocol: @source.account.url_protocol
      )
      @source.auth_url(host, protocol)
    end

    def approvable
      @source.approvable
    end

    def created_on
      @source.created_at
    end

    def url
      host, protocol = resolved_host_and_protocol(
        workspace: @source.approvable.try(:workspace),
        fallback_host: @source.account.host,
        fallback_protocol: @source.account.url_protocol
      )
      @source.public_url(host, protocol)
    end

    def id
      @source.id
    end

    def agent
      @source.member
    end
    alias member agent

    def delegatee_name
      @source.delegatee.name
    end

    def change
      @source.approvable
    end

    def ticket
      @source.approvable
    end

    def user
      @source.user
    end

    def member_id
      @source.member_id
    end

    def last_approver_name
      last_approver&.name
    end

    def last_approver
      @source.last_approver
    end

    def last_approval_remark
      final_approval = @source.final_approval
      return '' unless final_approval
      final_approval[:remark]&.dig(0, 1) || ''
    end

    def last_approval_status
      final_approval = @source.final_approval
      return '' unless final_approval
      approval_status = final_approval[:approval_status]
      approval_status_key = ::Itil::Approval::APPROVAL_NAMES_BY_KEY[approval_status]
      approval_status_key ? I18n.t("itil.ticket.approvals.#{approval_status_key}") : ''
    end

    def approval_group_name
      @source.group.name
    end

    def approval_group_status
      group_status_key = ::Itil::Approval::APPROVAL_NAMES_BY_KEY[@source.group.status]
      I18n.t("itil.ticket.approvals.#{group_status_key}")
    end

    def comments
      approvals = @source.matching_approvals.select do
        |approval| Itil::Approval.is_rejected_or_approved.include?(approval[:approval_status])
      end.map do
        |approval| ::Approval::Record::Base.call(response: approval)
      end || []
      return '' if approvals.empty?

      get_approval_comments_table(approvals)
    end

    private

    def get_approval_comments_table(approvals)
      table_skeleton = %Q{</br><div> <table style="border-collapse: collapse;"><tr>}
      approval_headers = @source.account.parallel_approvals? ? APPROVAL_COMMENTS_NEW_HEADERS : APPROVAL_COMMENTS_HEADERS
      approval_headers.each do |header|
        table_skeleton += %Q{<th style="border: 1px solid #A8CEFF; background-color: #E0F0FF; text-align: left; padding: 14px 28px 13px 19px; font-size: 14px;color: #454D5A;font-weight: 600;letter-spacing: 0.3px;">}
        table_skeleton += I18n.t(header)
        table_skeleton += '</th>'
      end
      approval_count = approvals.size
      approvals.each.with_index(1) do |approval, index_value|
        approval_row_html = get_approval_comment_row(approval, approval_count.eql?(index_value))
        table_skeleton += approval_row_html
      end
      table_skeleton += '</tr></table></div>'
      table_skeleton
    end

    def get_approval_comment_row(approval, last_row = false)
      remarks = approval.remark.blank? ? '' : approval.remark[0][1]
      approval_status_key = ::Itil::Approval::APPROVAL_NAMES_BY_KEY[approval.approval_status]
      status = I18n.t("itil.ticket.approvals.#{approval_status_key}", locale: :en)
      approver_display_name = approver_display_name_for_comment_row(approval)
      approval_status_color_css = "color: #{APPROVAL_STATUS_COLOR_CODES[approval_status_key]};"

      td_style = 'border-left: 1px solid #A8CEFF; border-right: 1px solid #A8CEFF; text-align: left; padding: 14px 28px 13px 19px;letter-spacing: 0.3px;'
      border_bottom_style = last_row ? 'border-bottom: 1px solid #A8CEFF;' : ''
      remark_font_weight = 'font-weight: 400;'
      regular_font_weight = 'font-weight: 420;'

      approval_row_html = '<tr>'
      approval_row_html += "<td style=\"#{td_style} #{regular_font_weight} #{border_bottom_style}\"> #{approver_display_name} </td>"
      approval_row_html += "<td style=\"#{td_style} #{regular_font_weight} #{border_bottom_style}\"> #{approval.group.name} </td>" if @source.account.parallel_approvals?
      approval_row_html += "<td style=\" #{td_style} #{regular_font_weight} #{border_bottom_style} #{approval_status_color_css}\"> #{status} </td>"
      approval_row_html += "<td style=\"#{td_style} #{remark_font_weight} #{border_bottom_style}\"> #{remarks} </td>"
      approval_row_html += '</tr>'

      approval_row_html
    end

    # Remark shape when a delegatee acted: [[status, text, epoch, { delegatee_id: id }]]
    # e.g. [[1, "by delegatee", 1779348207, { delegatee_id: 18968 }]]
    # Member self-approve with delegation configured omits index 3: [[1, "by agent (not delegatee)", 1779349309]]
    def approver_display_name_for_comment_row(approval)
      approver = approval.member.name
      return approver unless remark_delegatee_id(approval)

      delegatee = approval.delegatee
      delegatee ? delegatee.name : approver
    end

    def remark_delegatee_id(approval)
      remark = approval.remark
      return nil if remark.blank?

      entry = remark.last
      return nil unless entry.is_a?(Array) && entry[3].is_a?(Hash)

      entry[3][:delegatee_id] || entry[3]['delegatee_id']
    end
  end
end
