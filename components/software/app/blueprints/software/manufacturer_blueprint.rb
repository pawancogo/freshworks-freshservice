# frozen_string_literal: true
class Software::ManufacturerBlueprint < ApplicationBlueprint
	
	view :associated_skeleton do 
		fields :name, :user_id
	end
end
