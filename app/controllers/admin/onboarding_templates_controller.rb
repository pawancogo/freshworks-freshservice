class Admin::OnboardingTemplatesController < Admin::AdminController

	before_action { |c| c.requires_feature :employee_onboarding }
	before_action :load_item, only: [:edit, :update, :destroy]
	before_action :load_form_config, only: [:new, :edit]
	before_action :validate_field_ids, :validate_item_ids, only: [:create, :update]
	before_action :build_item, only: [:create]

	def new
		response = { form_config: @form_config, custom_fields: fetch_placeholders }
		response[:predecessor_tickets] = get_predecessor_tickets
		render json: response
	end

	def edit
		response = { template: @item, form_config: @form_config, custom_fields: fetch_placeholders }
		status_id = @item.template_data.dig('status')
		response[:workspace_id] = @item.template_data.dig('custom_data', 'workspace_id')
		response[:current_status] = status_id if status_id.present?
		response[:predecessor_tickets] = get_predecessor_tickets(@item)
		render json: response
	end

	def index
		items = current_account.onboarding_templates
		response = { groups: current_account.groups_from_cache }
		workspaces = current_account.workspaces.active_workspaces.visible
		workspace_ids = workspaces.map(&:display_id)

			response.merge!(
				{
					workspaces: WorkspaceBlueprint.render_as_hash(workspaces, { view: :eob_eof_workspace_dropdown }),
					ws_groups: form_ws_groups(workspace_ids)
				}
			)
		response[:ticket_heirarchy], response[:template] = construct_response(items)
	  render json: response
	end

	def create
		response = @item.save ? { template_id: @item.id } : { errors: @item.errors }
		response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
		render :json => response
	end

	def update
		response = @item.update(params[nscname]) ? { template_id: @item.id } : { errors: @item.errors }
		response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
		render :json => response
	end

	def destroy
		response = ((update_successor_ticket(@item.id) && @item.destroy) ? { success: true } : { errors: @item.errors })
		response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
		render :json => response
	end

	private

	def load_item
		@item = scoper.find(params[:id])
	end

	def construct_response(templates = nil, ticket_heirarchy = {}, response = {})
		templates ||= current_account.onboarding_templates.reload
		templates.each do |template|
			response["#{template.id}"] = template
			ticket_heirarchy["#{template.id}"] = [] if ticket_heirarchy["#{template.id}"].blank?
			ticket_heirarchy["#{template.parent_template_id}"] = (ticket_heirarchy.dig("#{template.parent_template_id}").present? ? ticket_heirarchy["#{template.parent_template_id}"].append(template.id) : [template.id]) if template.parent_template_id.present? && ![1, 0].include?(template.parent_template_id)
		end
		return ticket_heirarchy, response
	end

	def get_predecessor_tickets(current_template = nil)
		predecessor_tkts = []
		if current_template.present?
			@skip_template = [current_template.id]
			ticket_heirarchy = construct_response.first
			get_skip_template(ticket_heirarchy, current_template.id)
			@skip_template.flatten!
		end
		sql_condition = "id not in (#{@skip_template&.join(',')}) and " if @skip_template.present?
		current_account.onboarding_templates.where("#{sql_condition.to_s} (parent_template_id != 1 or parent_template_id is null)").each do |template|
			predecessor_tkts << { id: template.id, name: template.name, group_id: template.template_data.dig(:custom_data, :group_id) }
		end
		predecessor_tkts
	end

	def get_skip_template(ticket_heirarchy, predecessor_template)
		ticket_heirarchy[predecessor_template.to_s].each do |successor_template_id|
			return @skip_template if @skip_template.include?(successor_template_id)
			get_skip_template(ticket_heirarchy, successor_template_id) if ticket_heirarchy[successor_template_id.to_s].present?
			@skip_template << successor_template_id
		end
		@skip_template
	end

	def update_successor_ticket(template_id, response = true)
		current_account.onboarding_templates.where("parent_template_id = #{template_id}").each do |template|
			template.template_data['status'] = ::Ticket::TicketField::TicketStatus::OPEN
			response = template.update({ parent_template_id: nil })
			return response unless response
		end
		response
	end

	def build_item
		@item = scoper.new
		@item.attributes = params[nscname]
	end

	def form_ws_groups(workspace_ids)
		current_account.groups_from_cache.group_by(&:workspace_id).slice(*workspace_ids)
	end

	def load_form_config
		@form_config = {:fields => {}, :items => {}}
		@form_config.keys.each do |key|
			send("fetch_#{key}_hash")
		end

		has_section_fields = false
		onboarding_form.active_actor_ids.each do |actor_id|
			form = onboarding_form.actor_form(actor_id)
			has_section_fields = true and break if form.fields.any?(&:has_section?)
		end
		@form_config.merge!(has_section_fields: has_section_fields)
		unresolved_statuses = Helpdesk::TicketStatus.unresolved_statuses(current_account)
		ticket_statuses = []
		current_account.ticket_status_values_from_cache.each_with_object([]) do |st, ret|
			if unresolved_statuses.include?(st.status_id) && !st.deleted?
				ret = { name: CGI.unescapeHTML(Helpdesk::TicketStatus.translate_status_name(st, 'name')), value: st.status_id, sla: !st.stop_sla_timer }
				ticket_statuses << ret
			end
		end
		@form_config[:ticket_statuses] = ticket_statuses
		@form_config
	end

	def fetch_fields_hash
		form_data[:fields].each do |key, val|
			actor_id = key.split(".")[0]
			@form_config[:fields][actor_id] ||= []
			#field_attr - sends dependent & date only value if exists
			label = ((val[2] =~ /^cf/) || (val[2] =~ /^msf/) || previous_default_field.include?(val[2]) || actor_field?(val[2])) ? val[0] : I18n.t("js_translations.employee_onboarding.default_fields.#{val[2]}")
			@form_config[:fields][actor_id] << {:label => label, :type => val[1], :value => key, :field_attr => val[3] }
		end
	end

	def fetch_items_hash
		return unless current_account.service_catalog_enabled?
		form_item_ids = all_actor_item_ids
		return unless form_item_ids.present?
		rem_ids = form_item_ids - get_used_item_ids
		return unless rem_ids.present?
		items = current_account.catalog_items.active.visible.includes([:category, :icon]).where(id: rem_ids).select('catalog_items.id, catalog_items.name, catalog_items.icon_name, catalog_items.category_id')
		items.each do |item|
			category_name = item.category_name
			item_icon = item.icon
			@form_config[:items][category_name] ||= []
			@form_config[:items][category_name] << {:id => item.id, :label => item.name, :icon_url => item.icon_url }
		end
	end

	def get_used_item_ids
		tmp_data = scoper.select(:template_data)
		item_ids = tmp_data.inject([]) {|arr, obj| arr << obj.template_data[:custom_data][:items]  }.flatten.uniq
		item_ids -= @item.get_item_data if @item.present?#for edit & update case
		item_ids
	end

	def validate_field_ids
		params[nscname][:template_data][:field_data] ||= []
		rem_field_ids = params[nscname][:template_data][:field_data] - form_data[:fields].keys#getting fields not present in form_data
		params[nscname][:template_data][:field_data] -= rem_field_ids
	end

	def validate_item_ids
		params[nscname][:template_data][:custom_data][:items] = (params[nscname][:template_data][:custom_data][:items] || []).map(&:to_i)
		rem_item_ids = params[nscname][:template_data][:custom_data][:items] - all_actor_item_ids #getting items not present in form_data
		rem_item_ids += get_used_item_ids #adding already used item_ids
		params[nscname][:template_data][:custom_data][:items] -= rem_item_ids
	end

	def previous_default_field
		%w[employee_name doj employee_email_address reporting_manager department_name]
	end

	def actor_field?(name)
	   name.gsub('actor_', '').to_i != 0
	end

	def fetch_placeholders
		onboarding_form.fetch_placeholders
	end

	def form_data
		@ob_form_data ||= onboarding_form.form_data
	end

	def onboarding_form
		@ob_form ||= current_account.employee_onboarding_form
	end
	

	def all_actor_item_ids
		@all_actor_item_ids ||= current_account.onboarding_kits.each_with_object([]) { |kit, res| kit.item_data.collect { |elem| res << elem['id'] } }
	end

	def scoper
		current_account.onboarding_templates
	end

	def nscname
		:employee_onboarding_template
	end

	def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
	  [:name, :parent_template_id, {template_data: {}}]
  end
end
