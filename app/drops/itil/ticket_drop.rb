class Itil::TicketDrop < BaseDrop

	include Rails.application.routes.url_helpers

	def initialize(source)
		super source
	end

	def id
		@source.id
	end

	def name
		@source.name
	end

end