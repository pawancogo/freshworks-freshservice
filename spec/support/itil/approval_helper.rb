module Itil::ApprovalHelper
	def create_approval params = {}
		parameters = {
			approvable_id: (params[:approvable] || create_change).id,
			member_id: params[:member_id] || User.first.id,
			delegatee_id: params[:delegatee_id] || User.first.id,
			token: Faker::Lorem.sentence,
			deleted: false,
			remark: params[:remark] || Faker::Lorem.sentence
		}
		parameters[:approval_status] = params[:status] if params[:status]
		parameters[:email_content] = params[:email_content] if params[:email_content]
		parameters[:approvable_type] = params[:approvable_type] if params[:approvable_type]
		parameters[:level_id] = params[:level_id] if params[:level_id]
		FactoryBot.create(:itil_approvals, parameters)
	end

	def create_service_request_approval params = {}
		parameters = {
			approvable_id: (params[:approvable] || create_ticket).id,
			member_id: params[:member_id] || User.first.id,
			delegatee_id: params[:delegatee_id] || User.first.id,
			token: Faker::Lorem.sentence,
			deleted: false,
			remark: [[params[:status], params[:remark] || Faker::Lorem.paragraph, Time.now.to_i]]
		}
		parameters[:approval_status] = params[:status] if params[:status]
		parameters[:email_content] = params[:email_content] if params[:email_content]
		FactoryBot.create(:service_request_approvals, parameters)
	end

	def create_approval_payload(user_id, approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone))
		{ notified_to: [user_id], approval_type: approval_type }
	end

	def approval_response(approval)
		{
			id: approval.id,
			remark: approval.remark,
			approval_sent: approval.created_at,
			status: approval.approval_status_hash,
			approval_url: approval.public_url(approval.delegatee_id == User.current.try(:id)),
			approvable: {
				human_display_id: approval.approvable.human_display_id,
				subject: approval.approvable.subject,
				status: approval.approvable.status_name,
				priority: approval.approvable.priority_hash
			}
		}
	end
end
