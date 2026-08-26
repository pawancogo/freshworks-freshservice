# encoding: utf-8
class Itil::AttachmentsController < Helpdesk::AttachmentsController

	def scoper
		current_account.itil_attachments
	end
end
