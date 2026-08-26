class AddNoteToRelatedTickets < BaseWorker

	sidekiq_options queue: :relatedtickets

	def perform(args)

		begin
		
			original_reply = Account.current.notes.find_by(id: args[:note_id])
			ticket = original_reply.notable

			shared_attachments_list = original_reply.shared_attachments
			cloud_files_list  = original_reply.cloud_files

			ticket.minor_tickets.each do |minor_ticket|
				#create note and add
				note = minor_ticket.notes.build(:note_body_attributes=>{:body_html => original_reply.body_html},
												:source => 2,
												:private => false,
												:user_id => original_reply.user_id)

				shared_attachments_list.each do |shared_attachment|
					note.shared_attachments.build(:attachment_id => shared_attachment.attachment_id)
				end

				cloud_files_list.each do |cloud_file|
					note.cloud_files.build({
											:url => cloud_file.url,
											:filename => cloud_file.filename,
											:application_id => cloud_file.application_id
											})
				end

				note.save_note!
		
			end
		rescue Exception => e
			NewRelic::Agent.notice_error(e)
		end
	end

end