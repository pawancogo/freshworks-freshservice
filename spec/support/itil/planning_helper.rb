module Itil::PlanningHelper

	def construct_plan_params params
		result = {
			:type => params[:plan],
			:mod => params[:type].pluralize,
			:id => params[:id],
			:format => params[:format] || 'js'
		}
		result[:type] = result[:type].to_s if params[:type] == "change"
		if params[:action].try(:eql?, :update_analysis)
			result[params[:plan].to_sym] = {
				:description_html => params[:description] || Faker::Lorem.paragraph
			}
		end
		result[:planning_fields] = params[:planning_fields] || nil
		result
	end

end