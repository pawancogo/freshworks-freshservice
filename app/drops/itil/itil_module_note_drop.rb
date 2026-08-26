class Itil::ItilModuleNoteDrop < Itil::ItilModuleDrop

	include Rails.application.routes.url_helpers

	self.liquid_attributes += [:private]

	def initialize(source)
		super source
	end

	def id
		@source.id
	end

	def commenter
		@source.user
	end

	def body_text
		last_reply = Nokogiri::HTML(CGI.unescapeHTML(@source.body_html))
		last_reply.xpath('//div[@class="freshdesk_quote"]').remove
		last_reply.content.strip()
	end

end