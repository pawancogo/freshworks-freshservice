class Integrations::MsteamsNotifications < BaseWorker
	include IntegrationServices::Networking
	include Integrations::Constants
	sidekiq_options queue: :integrationbg_Worker

	MODEL_CHANGES_KEY_MAP = { group: "group_updated" }.freeze

	def perform(args)
		payload = send("#{args[:entity]}_payload", args)
		push_notification_to_teams(payload)
	end

	def self.default_http_options
      @@default_http_options ||= {
        :request => {:timeout => 10, :open_timeout => 5},
        :ssl => {:verify => false, :verify_depth => 5},
        :headers => {}
      }
    end

	def ticket_payload(args)
		set_params(args)
		params = {
						"type" => args[:action],
						"tenant_id" => @installed_app.configs[:inputs]["tenant_id"],
						"user"=> {"id"=> notify_member(args)},
						"actor"=> @user_name,
						"ticket" => {
							"subject" => @ticket.subject,
							"description_text" => @ticket.description,
							"status" => Helpdesk::TicketStatus.status_names_by_key(Account.current)[@ticket.status],
							"priority" => TicketConstants::PRIORITY_NAMES_BY_KEY[@ticket.priority],
							"id"=> @ticket.display_id,
							"due_by" => @ticket.due_by,
							"type"=> @ticket.ticket_type,
							"requested_items" => requested_items_info
						}
				}
		send("add_#{args[:action]}_info",params,args)
	end

	def push_notification_to_teams(payload)
		bot_end_point = Integrations::OauthHelper::get_oauth_keys('msteams').symbolize_keys!
		url = "#{bot_end_point[:bot_url]}/fs/notifications"
		response = http_post(url,payload.to_json)
	end

	private

	def set_params(args)
		@ticket = Account.current.tickets.find_by(id: args[:act_on_id])
		@user_name = args[:actor_id] ? Account.current.all_users.find_by(id: args[:actor_id]).name : 'System'
		@installed_app = Account.current.installed_app_data(:msteams)
	end

	def add_assignee_info params,args
		flush_params(params) and return unless @installed_app.configs[:inputs][MODEL_CHANGES_KEY_MAP[:group]]
		params.except!("user")
		group_info = {"group" => {"id" => @ticket.group_id}, "isGroup": true}
		params.merge!(group_info)
		params
	end

	def notify_member(args)
		args[:user] ? args[:user] : @ticket.responder_id
	end

	def flush_params params
		 params.clear
	end

	def requested_items_info
		return [] if @ticket.incident?
		requested_items = @ticket.requested_catalog_items.includes(:item)
		::Ticket::RequestedItemBlueprint.render_as_hash(requested_items, view: :bots_api)
	end
end
