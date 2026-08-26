module Public::ApprovalsHelper
include Itil::ApprovalHelperMethods
	def button_name(status)
		case status
			when "Approved"	
		 		name = "Approve"
			when "Rejected"
				name = "Reject"
			when "Request for Info"
				name = "Request More Info"
			else
				name = status
		end
		return name
	end
end