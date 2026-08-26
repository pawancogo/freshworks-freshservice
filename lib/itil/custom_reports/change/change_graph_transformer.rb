class Itil::CustomReports::Change::ChangeGraphTransformer < Itil::CustomReports::GraphTransformer
	include Itil::CustomReports::Change::ChangePostTransform

	def initialize (args)
		super(args)
	end

end