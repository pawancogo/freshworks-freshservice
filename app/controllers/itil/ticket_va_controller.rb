class Itil::TicketVaController < Itil::VaRulesController
  layout :page_layout
  
  include Itil::TicketVaControllerMethods
  
  def module_type
    @module_type ||= "ticket"
  end

  private
  	# overriding methods from va_rules_controller for subconditions handling
  	def set_filter_data
		if params[:filter_data].include?("subconditions".freeze)
			@va_rule.filter_data = params[:filter_data].blank? ? [] : ActiveSupport::JSON.decode(params[:filter_data])
			nested_params(@va_rule.filter_data)
		else
			super
		end
	end

	def edit_data
		edit_subconditions_data(@va_rule.filter_data)
		super
	end

    def nested_params(data)
		data.each { |f|
			if f['nested_rules'].present?
			 	f['nested_rules'] = decode_and_symbolize_keys(f['nested_rules'])
			elsif f['subconditions'].present?
				decode_subconditions(f)
			end
		}
	end
end
