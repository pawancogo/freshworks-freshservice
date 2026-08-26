class Itil::ApprovalDrop < BaseDrop
	include Rails.application.routes.url_helpers

	APPROVAL_COMMENTS_HEADERS = ['cmdb.contract.approver', 'filter_options.approval_status', 'itil.approvals.remarks.remark']
	APPROVAL_STATUS_COLOR_CODES = {
		approved: "#75C484",
		rejected: "#F65050"
	}

	def initialize(source)
		super source
	end

	def id
		@source.id
	end

	def agent
		@source.member
	end
	alias_method :member, :agent

	def delegatee_name
		@source.delegatee.name
	end

	def change
		@source.approvable
	end

	def url
		host, protocol = resolved_host_and_protocol(
			workspace: @source.approvable.try(:workspace),
			fallback_host: @source.account.host,
			fallback_protocol: @source.account.url_protocol
		)
		@source.public_url(false, host, protocol)
	end

	def delegatee_url
		return @source.public_url(true) unless Account.current&.multiple_portals_itsm_enabled?

		host, protocol = resolved_host_and_protocol(
			workspace: @source.approvable.try(:workspace),
			fallback_host: @source.approvable.try(:portal_host),
			fallback_protocol: @source.account.url_protocol
		)
		@source.public_url(true, host, protocol)
	end

	def portal_url
		return @source.public_url unless Account.current&.multiple_portals_itsm_enabled?

		host, protocol = resolved_host_and_protocol(
			workspace: @source.approvable.try(:workspace),
			fallback_host: @source.approvable.try(:portal_host),
			fallback_protocol: @source.account.url_protocol
		)
		@source.public_url(false, host, protocol)
	end

	def auth_url
		return @source.auth_url unless Account.current&.multiple_portals_itsm_enabled?

		host, protocol = resolved_host_and_protocol(
			workspace: @source.approvable.try(:workspace),
			fallback_host: @source.approvable.try(:portal_host),
			fallback_protocol: @source.account.url_protocol
		)
		@source.auth_url(false, host, protocol)
	end

	def user
		@source.user
	end

	def approvable
		@source.approvable
	end

	def member_id
		@source.member_id
	end

	def created_on
		@source.created_at
	end

	def comments
		approvals = @source.approvable.matching_approvals.includes(:member).where(approval_status: ::Itil::Approval.is_rejected_or_approved)
		return "" if approvals.empty?
	  	get_approval_comments_table(approvals)
	end

	def last_approver_name
		@source.approvable.get_final_approval&.member&.name
	end

	def last_approver
		@source.approvable.get_final_approval&.member
	end

	def last_approval_remark
		final_approval = @source.approvable.get_final_approval
		final_approval&.remark&.dig(0, 1) || ''
	end

	def last_approval_status
		approval_status = @source.approvable.get_final_approval&.approval_status
		approval_status_key = ::Itil::Approval::APPROVAL_NAMES_BY_KEY[approval_status]
		approval_status_key ? I18n.t("itil.ticket.approvals.#{approval_status_key}") : ''
	end

	private

	def get_approval_comments_table(approvals)
		table_skeleton = "</br><div> <table style=\"border-collapse: collapse;\"><tr>"
		APPROVAL_COMMENTS_HEADERS.each do |header|
			table_skeleton.concat("<th style=\"border: 1px solid #A8CEFF; background-color: #E0F0FF; text-align: left; padding: 14px 28px 13px 19px; font-size: 14px;color: #454D5A;font-weight: 600;letter-spacing: 0.3px;\">")
			table_skeleton.concat(I18n.t(header))
			table_skeleton.concat("</th>")
		end
		approval_count = approvals.size
		approvals.each.with_index(1) do |approval, index_value|
			approval_row_html = get_approval_comment_row(approval, approval_count.eql?(index_value))
			table_skeleton.concat(approval_row_html)
		end
		table_skeleton.concat("</tr></table></div>")
		table_skeleton
	end

	def get_approval_comment_row(approval, last_row=false)
		remarks = approval.remark.blank? ? "" : approval.remark[0][1]
		approval_status_key = ::Itil::Approval::APPROVAL_NAMES_BY_KEY[approval.approval_status]
		status = I18n.t("itil.ticket.approvals.#{approval_status_key}",locale: :en)
		approver = approval.member.name
		check_delegatee = (@source.remark && @source.remark.dig(0, 3)) ? delegatee_name : approver
		approval_status_color_css = "color: #{APPROVAL_STATUS_COLOR_CODES[approval_status_key]};"

		td_style = 'border-left: 1px solid #A8CEFF; border-right: 1px solid #A8CEFF; text-align: left; padding: 14px 28px 13px 19px;letter-spacing: 0.3px;'
		border_bottom_style = last_row ? 'border-bottom: 1px solid #A8CEFF;' : ''
		remark_font_weight = 'font-weight: 400;'
		regular_font_weight = 'font-weight: 420;'

		approval_row_html = "<tr>"
		approval_row_html.concat("<td style=\"#{td_style} #{regular_font_weight} #{border_bottom_style}\"> #{check_delegatee} </td>")
		approval_row_html.concat("<td style=\" #{td_style} #{regular_font_weight} #{border_bottom_style} #{approval_status_color_css}\"> #{status} </td>")
		approval_row_html.concat("<td style=\"#{td_style} #{remark_font_weight} #{border_bottom_style}\"> #{remarks} </td>")
		approval_row_html.concat("</tr>")

		approval_row_html
	end
end
