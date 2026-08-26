class Itil::CatalogRequestedItemDrop < BaseDrop

	def initialize(source)
		super source
	end

	def created_on
	    @source.created_at
	end

end
