class ScenarioBulkExecution < BaseWorker
	sidekiq_options queue: :scenario_execution

	include Helpdesk::Utils::LocaleMethods
	include BusinessRules::ExecControllerMethods
	include BusinessRules::Helper::TicketParamsHelper

	def perform args
		params = args[:params] || { scenario_id: args[:scenario_id], ids: args[:ids] }
		params.deep_symbolize_keys!
		set_current_user(args)
		items = load_items(params[:ids])
		va_rule = Account.current.scn_automations.find(params[:scenario_id])
		set_locale
		update_reports_in_bulk = is_bulk_update_reports_reqd?(va_rule)
		items.each do |ticket|
			begin
				Rails.logger.info "#{ticket.human_display_id} : Scenario not in ticket workspace" and next if Workspace.multi_workspace_mode? && ticket.workspace_id != va_rule.workspace_id
				init_counters if update_reports_in_bulk
				ticket.skip_closure_rules = true
				# Validate business rules. Log message and proceed to next ticket if any business rule violations; TODO temp flag need to be removed.
				scenario_params = (@scenario_params ||= convert_scenario_actions_to_param(va_rule, ticket))
				validate_business_rules(:agent, :edit_form, scenario_params, nil, ticket, false, nil, {render: false}) if scenario_params.present?
				Rails.logger.info "#{ticket.human_display_id} : #{ticket.errors[:business_rules].first}" and next if ticket.errors[:business_rules].present?
				#triggering scenario in :all type to avoid segregation of aysnc operations like addition of task, comment
				va_rule.trigger_scenario(ticket, User.current)
				ticket.schema_less_ticket.update_report_hash if update_reports_in_bulk
				ticket.save!
				ticket.manual_publish_to_rmq("update".freeze, RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {manual_publish: true, skip_comparison: true}) if update_reports_in_bulk
				ticket.create_activity(User.current, 'activities.tickets.execute_scenario.long',
				                      { 'scenario_name' => va_rule.name }, 'activities.tickets.execute_scenario.short')
			rescue => e
				puts "Exception occured #{e.message}"
			ensure
				reset_counters  if update_reports_in_bulk
			end
		end 
	ensure
		reset_counters if update_reports_in_bulk
		User.reset_current_user
		I18n.locale = I18n.default_locale
    end

    private

	def load_items display_ids
		Account.current.tickets.visible.permissible(User.current).where("display_id IN (?)",display_ids)
	end

	def init_counters
		Helpdesk::SchemaLessTicket::REPORT_COUNT_LIST.each {|item|  Thread.current[item] = 0 }
	end

	def reset_counters
		Helpdesk::SchemaLessTicket::REPORT_COUNT_LIST.each { |item|  Thread.current[item] = nil }
	end

	def is_bulk_update_reports_reqd?(va_rule)
		va_rule.action_data.detect {|action| VaRule::ASYNC_ACTIONS.include?(action[:name])}
	end

end
