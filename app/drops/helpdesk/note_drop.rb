class Helpdesk::NoteDrop < BaseDrop

	include Rails.application.routes.url_helpers

	self.liquid_attributes += [:private]

	def initialize(source)
		super source
	end

	def id
		source.id
	end

	def user
		@source.user
	end

	def commenter
		@source.user
	end

	def note_ticket
		@source.notable
	end

	def description
	 	@source.body_html
	end

	def description_text
		@source.body
	end

	def body
		resolved_portal = @context&.registers&.dig(:resolved_portal)
		@source.liquidize_body(resolved_portal: resolved_portal)
	end

	def body_text
		last_reply = Nokogiri::HTML(CGI.unescapeHTML(@source.body_html))
		last_reply.xpath('//div[@class="freshdesk_quote"]').remove
		last_reply.content.strip()
	end

	def created_on
	    @source.created_at
	end

	def survey_result
		@source.survey_remark.survey_result.rating unless @source.survey_remark.nil?
	end

	def attachments
	   @source.all_attachments
	end

	def api_attachments
		::Helpdesk::AttachmentBlueprint.render_as_json(attachments, view: :public_api, options: {})
	end

	def note_source
		@source.source
	end

	def cloud_files
		@source.cloud_files 
	end

	def cc_content
    CcViewHelper.new(@source, @source.cc_emails_hash[:cc_emails], @source.cc_emails_hash[:dropped_cc_emails]).cc_content
  end

end