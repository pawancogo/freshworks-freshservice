# frozen_string_literal: true

class PurgeDraftAttachments < MigrationTemplates::TenantJobExecutor
	class << self
		def process_per_tenant(account, args)
			purge_draft_age = 1.day.ago
			Helpdesk::Attachment.standalone.where("created_at < ?", purge_draft_age.to_fs(:db)).find_in_batches(batch_size: 300) do |attachments|
				attachments.each do |attachment|
					attachment.destroy
				end
			end
			Itil::Attachment.standalone.where("created_at < ?", purge_draft_age.to_fs(:db)).find_in_batches(batch_size: 300) do |attachments|
				attachments.each do |attachment|
					attachment.destroy
				end
			end
			Helpdesk::SharedAttachment.standalone.where("created_at < ?", purge_draft_age.to_fs(:db)).find_in_batches(batch_size: 300) do |attachments|
				attachments.each do |attachment|
					attachment.attachment.destroy if attachment.attachment.shared_attachments.count == 1
					attachment.destroy
				end
			end

			Helpdesk::CloudFile.standalone.where("created_at < ?", purge_draft_age.to_fs(:db)).find_in_batches(batch_size: 300) do |attachments|
				attachments.each do |attachment|
					attachment.destroy
				end
			end
			args
		end
	end
end