module Itil::StatusHelper

	def create_custom_status(params)
		status_custom_field = @account.itil_fields.where("field_type = 'default_status' AND type = ? ", params[:type]).first
		# rspec-mocks works on only one instance hence deleting all the rest in transaction.
		@account.itil_statuses.where(custom_field_id: status_custom_field.id).delete_all
		FactoryBot.create(:itil_status, custom_field_type: params[:type], custom_field_id: status_custom_field.id, deleted: params[:deleted] || 0)
	end

end