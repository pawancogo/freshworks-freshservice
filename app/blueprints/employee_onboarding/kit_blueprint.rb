class EmployeeOnboarding::KitBlueprint < ApplicationBlueprint
	view :associated_skeleton do
		fields :id, :name, :actor_id
	end

	view :private_api_show do
		include_view :associated_skeleton
		field :conditions
		field :items
	end
end
