module Search::SearchResultJson

	include ApplicationHelper
	include ActionView::Helpers::DateHelper
	include Itil::Search::ProjectResultJson
	include Asset::CiTypeToAssetType
  include Itil::Search::FreshreleaseSearchHelper

	TICKET_SEARCH_FIELDS = ["display_id", "subject", "requester"].freeze

  def helpdesk_archived_db_ticket_json(ticket)
    {
			id: ticket.id,
			result_type: 'helpdesk_ticket',
			subject: ticket.es_highlight('subject'),
      description: "",
			created_at: ticket.created_at
		}.merge!(archived_ticket_fields_for_note(ticket)).merge!(suggest_json(subject_with_display_id(ticket), helpdesk_ticket_path(ticket.display_id), ticket))
	end

	def helpdesk_ticket_json ticket
		return ticket_search_json(ticket) if @search_by_field
		return suggest_json(%{#{ticket.es_highlight('subject')} (##{ticket.display_id})},
				helpdesk_ticket_path(ticket), ticket) if @suggest
		{
			id: ticket.id,
			result_type: 'helpdesk_ticket',
			subject: ticket.es_highlight('subject'),
			description: ticket.es_highlight('description'),
			created_at: ticket.created_at,
      workspace_id: ticket.workspace_id
		}.merge!(ticket_fields_for_note(ticket))
	end

	def ticket_search_json(ticket)
		search_field = TICKET_SEARCH_FIELDS.include?(params[:search_field]) ? params[:search_field] : "subject"
		to_ret = {
			:id => ticket.id,
			:display_id => ticket.display_id,
			:subject => h(ticket.subject),
			:ticket_type => ticket.ticket_type,
			:created_at => ticket.created_at,
			:created_at_int => ticket.created_at.to_i,
			requester_name: ticket.requester_name,
			vip_user: ticket.requester.vip_user,
			:ticket_path => helpdesk_ticket_path(ticket),
			:searchKey => (search_field == "requester") ? "#{ticket.requester_name} #{ticket.from_email}" : ticket.send(search_field),
			:ticket_info => t("ticket.merge_ticket_list_status_created_at", 
							:username => "<span class='muted'>#{ticket.requester}</span>", 
							:time_ago => time_ago_in_words(ticket.created_at))
		}
    to_ret[:workspace_id] = ticket.workspace_id
    to_ret
	end

  def archived_ticket_fields_for_note(ticket)
		{
      ticket_priority: h(ticket.priority_name),
      ticket_group: h(ticket.group_name),
      ticket_display_id: h(ticket.human_display_id),
      ticket_path: helpdesk_ticket_path(ticket.display_id),
      avatar_url: user_avatar_url(ticket.requester),
      ticket_info: t("ticket.ticket_list_status_closed_at",
              username: requester(ticket),
              time_ago: time_ago_in_words(ticket.closed_at || ticket.updated_at)),
      ticket_status: h(Helpdesk::TicketStatus.translate_closed_status),
      ticket_status_label: Helpdesk::TicketField.customised_labels_for_default_fields[:status],
      ticket_workspace_name: h(ticket.workspace_name),
      responder_id: (ticket.responder.id if ticket.responder.present?),
      responder_name: (ticket.responder.blank? ? '-' : ticket.responder.name),
      is_msp_mode: Account.current.msp?
    }
	end

	def parent_mod_details(task)
		parent_mod_data = task.taskable
		{
      parent_display_id: parent_mod_data.human_display_id,
      parent_module_path: "/a/#{parent_module(task).pluralize}/#{parent_mod_data.display_id}",
      parent_subject: parent_mod_data.subject,
      is_msp_mode: Account.current.msp?
		}
	end

	def ticket_fields_for_note ticket
		{
      :ticket_priority => h(ticket.priority_name),
      :ticket_group => h(ticket.group_name),
      :ticket_display_id => h(ticket.human_display_id),
      :ticket_path => helpdesk_ticket_path(ticket),
      :avatar_url => user_avatar_url(ticket.requester),
      :ticket_info =>  t("ticket.ticket_list_status_" + ticket.ticket_states.current_state, 
              :username => requester(ticket),
              :time_ago => 
            time_ago_in_words(ticket.ticket_states.send(ticket.ticket_states.current_state))),
      :ticket_status => h(ticket.status_name),
      ticket_status_label: Helpdesk::TicketField.customised_labels_for_default_fields[:status],
      ticket_workspace_name: h(ticket.workspace_name),
      :responder_id => (ticket.responder.id unless ticket.responder.blank?),
      responder_name: (ticket.responder.blank? ? '-' : ticket.responder.name),
      is_msp_mode: Account.current.msp?
    }
	end

	alias_method :sr_fields_for_requested_item, :ticket_fields_for_note

	def helpdesk_note_json note
		ticket = note.notable
		return suggest_json(%{#{ticket.es_highlight('subject')} (##{ticket.display_id})},
					helpdesk_ticket_path(ticket), ticket) if @suggest
		{
			:id => note.id,
			:result_type => 'helpdesk_note',
			:notable_id => note.notable_id,
			:notable_subject => h(note.notable.subject),
			:body => h(truncate(note.body, :length => 250))
		}.merge!(ticket_fields_for_note(note.notable))
	end

  def user_json user
    is_agent = user.agent?
    path = if is_agent
      agent_path(user.agent)
    else
      Account.current.msp? ? "/a/clients/#{user&.tagged_workspace_id}?current_tab=contacts&selected_item=#{user.id}" : user_path(user)
    end
    ret_hash = {
      result_type: is_agent ? 'agent' : 'user',
      path: path
    }
    if @suggest
      ret_hash[:content] = user_suggest_content(user)
    else
      ret_hash[:id] = user.id
      ret_hash[:avatar_url] = user_avatar_url(user)
      ret_hash[:name] = "#{user.es_highlight('name')}"
      ret_hash[:email] = (user.email unless user.email.blank?)
      ret_hash[:phone] = (user.phone unless user.phone.blank?)
      ret_hash[:client] = user.workspace_name if Account.current.msp?
    end
    ret_hash
  end

	def topic_json topic
		return suggest_json(%{#{topic.es_highlight('title')}},
				discussions_topic_path(topic), topic) if @suggest
		{
			:id => topic.id,
			:result_type => 'topic',
			:title => topic.es_highlight('title'),
			:path => discussions_topic_path(topic),
			:forum_name => h(topic.forum.name),
			:forum_path => discussions_forum_path(topic.forum),
			:category_name => h(topic.forum.forum_category.name),
			:user_name => h(topic.user.name),
			:user_path => user_path(topic.user),
			:locked => topic.locked,
			:created_at => topic.created_at,
			:info => %{#{time_ago_in_words(topic.created_at)} #{t('search.ago')}},
			:description => truncate(topic.topic_desc, :length => 250),
			:searchKey => h(topic.title)
		}
	end

	def solution_article_json article
		if article.external?
			target = "_blank" 
			article_path = article.url
		else
			article_path = "/a/solutions/articles/#{article.id}"
		end
		if @suggest
			suggest_value = suggest_json(%{#{article.es_highlight('title').html_safe}},article_path, article)
			suggest_value[:target] = target
			return suggest_value
		end
		base = {
			id: article.id,
			result_type: 'solution_article',
			title: article.es_highlight('title').html_safe,
			path: article_path,
			folder_name: h(article.folder.translated_name_for(language: article.language)),
			# folder_id: article.folder_id,
			# category_id: article.folder.category_id,
			category_name: h(article.folder.category.translated_name_for(language: article.language)),
			folder_path: "/a/solutions/categories/#{article.folder.category_id}/folders/#{article.folder_id}",
			description: article.es_highlight('desc_un_html'),
			user_name: h(article.user.name),
			user_path: user_path(article.user),
			info: %{#{time_ago_in_words(article.created_at)} #{t('search.ago')}},
			target: target
		}
		base.merge!(deleted: article.deleted, modified_by: article.modified_by, updated_at: article.updated_at) if Account.current.er_solution_soft_delete?
		base
	end

	def itil_problem_json prb
    return suggest_json(%{#{prb.es_highlight('subject')} (##{prb.human_display_id})},
              itil_problem_path(prb), prb ) if @suggest
    {
      :id => prb.id,
      :result_type => 'itil_problem',
      :subject => prb.es_highlight('subject'),
      :description => prb.es_highlight('description'),
      :created_at => prb.created_at
    }.merge!(fields_for_itil_note(prb))
  end

  def itil_change_json chn
    return suggest_json(%{#{chn.es_highlight('subject')} (##{chn.human_display_id})},
              itil_change_path(chn), chn ) if @suggest
    {
      :id => chn.id,
      :result_type => 'itil_change',
      :subject => chn.es_highlight('subject'),
      :description => chn.es_highlight('description'),
      :created_at => chn.created_at
    }.merge!(fields_for_itil_note(chn))
	end

  # sample response : for review & will remove after that

  # id: 3, result_type: "itil_task", subject: "taxi driver", description: "<span class=\"match\">robert</span> de niro",
  # created_at: Sat, 15 Nov 2025 18:49:34.000000000 IST +05:30, task_status: "open", task_status_label: "Status",
  # task_workspace_name: "IT", task_info: "From: <span class='muted'><a class='user_name' href='/users/1' target='_blank'>\n        <span class='emphasize'>Support</span>\n         </a></span>, Created: <span class='emphasize'>3 days ago</span>",
  # workspace_id: 2, owner_id: nil, owner_name: nil, task_path: "/a/tasks/view/all_tickets_tasks?parent_id=10&task_id=3&task_type=tickets", task_group: nil,
  # taskable_type: "Helpdesk::Ticket", task_display_id: "TSK-3",
  # avatar_url: "https://localhost-891639518961240784.int.myfreshworks.dev/api/v2/users/891639520279483275/image?variant=SMALL", parent_display_id: "INC-10", parent_module_path: "tickets/10", parent_subject: "ijhhjj", is_msp_mode: false}

  def itil_it_task_json(task)
  	return suggest_json(%{#{task.es_highlight('title')} (##{task.human_display_id})},
              task_view_url(task), task ) if @suggest
  	{
  		id: task.id,
      result_type: 'itil_task',
      subject: task.es_highlight('title'),
      description: task.es_highlight('description_text'),
      created_at: task.created_at,
      task_status: task.translated_status_name,
      task_workspace_name: task.workspace_name,
      task_info: t('itil.it_tasks.task_list_status',
							time_ago: task.created_at.strftime("%a, %d %b %Y at %-l:%M %p")),
      workspace_id: task.workspace_id,
      owner_id: task.owner&.id,
      owner_name: task.owner&.name,
      task_path: task_view_url(task),
      task_group: task.group&.name,
      taskable_type: task.taskable_type,
      task_display_id: task.human_display_id,
      avatar_url: user_avatar_url(task.user)
    }.merge!(parent_mod_details(task))
  end

	def client_json(client)
		return suggest_json(client_suggest_content(client), client_path(client), client) if @suggest

		{
			id: client.display_id,
			result_type: 'itil_client',
			subject: client.es_highlight('name'),
			description: client.description,
			created_at: client.created_at,
			itil_module_display_id: client.human_display_id,
			itil_module_path: client_path(client),
			avatar_url: client.preferences[:logo],
			itil_module_info: client_module_info(client),
			primary_contact: client_primary_contact(client),
			status: client_status(client)
		}
	end
	def cmdb_location_json(location)
		path = "/a/clients/#{location.workspace_id}?current_tab=locations&selected_item=#{location.id}"
		return location_suggest_json(location, path) if @suggest
		{
			id: location.id,
			result_type: 'cmdb_location',
			subject: location.es_highlight('name'),
			created_at: location.created_at,
			module_display_id: location.id,
			module_path: path,
			avatar_url: "<auto generated>",
			primary_contact: location.contact_name,
			postal: location.address&.zip,
			city: location.address&.city,
			country: location.address&.country,
			client: location.workspace_name,
		}
	end

  def itil_release_json rel
    return suggest_json(%{#{rel.es_highlight('subject')} (##{rel.human_display_id})},
              itil_release_path(rel), rel ) if @suggest
    {
      :id => rel.id,
      :result_type => 'itil_release',
      :subject => rel.es_highlight('subject'),
      :description => rel.es_highlight('description'),
      :created_at => rel.created_at
    }.merge!(fields_for_itil_note(rel))
  end

  def fields_for_itil_note itil_module
    module_name = itil_module.class.name.demodulize.downcase
    {
      :itil_module_priority => itil_module.priority_name,
      :itil_module_group => (itil_module.group.blank? ? 'No Group' : itil_module.group_name ),
      :itil_module_display_id => h(itil_module.human_display_id),
      :itil_module_path => send("itil_#{module_name}_path", itil_module),
      :avatar_url => user_avatar_url(itil_module.requester),
      itil_module_info: itil_module_info(itil_module, module_name),
      :itil_module_status => itil_module.status_name,
      :owner_id => (itil_module.owner_id unless itil_module.owner.blank?),
      :owner_name => (itil_module.owner.blank? ? '--' : itil_module.owner.name)
    }
  end

  def itil_module_info(itil_module, module_name)
  	if itil_module.itil_module_status.is_default
  		get_default_status_info(itil_module, module_name) # if the status is default we will return the hard coded status values along with requester and time ago
  	elsif itil_module.itil_module_state.status_updated_at
  		get_custom_status_info_with_time_ago(itil_module, module_name) # if the status is custom we will return translated custom status with updated time
  	else
  		get_custom_status_info_without_time_ago(itil_module, module_name) # for accounts before the introduction of status_updated_at column we wont know the exact time. So stripping the time part
  	end
  end

  def get_custom_status_info_without_time_ago(itil_module, module_name)
  	I18n.t("itil.change.list_custom_status_without_time_ago",
              username: "<span class='muted'>#{itil_module.requester}</span>",
              status: Itil::Status.status_id_by_key(Account.current, module_name)[itil_module.status])
  end

  def get_custom_status_info_with_time_ago(itil_module, module_name)
  	I18n.t("itil.change.list_custom_status_with_time_ago",
              username: "<span class='muted'>#{itil_module.requester}</span>",
              time_ago: time_ago_in_words(itil_module.itil_module_state.status_updated_at),
              status: Itil::Status.status_id_by_key(Account.current, module_name)[itil_module.status])
  end

  def get_default_status_info(itil_module, module_name)
  	current_state = itil_module.itil_module_state.current_state
  	I18n.t("itil.#{module_name}.list_status_" + current_state, username: "<span class='muted'>#{itil_module.requester}</span>", time_ago: time_ago_in_words(itil_module.itil_module_state.send(current_state)))
  end

  def itil_note_json note
    itil_module = note.notable
    return suggest_json(%{#{itil_module.es_highlight('subject')} (##{itil_module.human_display_id})},
              send("itil_#{itil_module.class.name.demodulize.downcase}_path", itil_module) , itil_module ) if @suggest
    {
      :id => note.id,
      :result_type => 'itil_note',
      :notable_id => note.notable_id,
      :notable_subject => h(note.notable.subject),
      :body => h(truncate(note.body, :length => 250))
    }.merge!(fields_for_itil_note(note.notable))
  end

  def cmdb_contract_json contract
    return suggest_json(%{#{contract.es_highlight('name')} (##{contract.human_display_id})}, 
                  cmdb_contract_path(contract), contract) if @suggest
    {
      :id => contract.id,
      :result_type => 'cmdb_contract',
      :avatar_url => user_avatar_url(contract.requester),
      :contract_path => cmdb_contract_path(contract),
      :name => h(contract.name),
      :contract_display_id => contract.human_display_id,
      :contract_info => t("search.contract.search_info", 
              :requested_by => (contract.requester.blank? ? "--" : contract.requester.name)),
      :description => contract.description.blank? ? "" : h(contract.description),
      :contract_type_label => t("search.contract.contract_type_label") ,
      :contract_type => contract.type_name,
      :contract_status_label => t("search.contract.contract_status_label"),
      :contract_status => contract.current_status,
      :approver_label => t("search.contract.approver_label"),
      :approver => contract.approver.try(:name) || "--"
    }
  end

  def cmdb_config_item_json ci
    return suggest_json(%{#{ci.es_highlight('name')} (##{ci.human_display_id})}, 
                  config_item_path(ci), ci) if @suggest
    {
      :id => ci.id,
      :result_type => 'cmdb_config_item',
      :avatar_url => user_avatar_url(ci.user),
      :ci_path => config_item_path(ci),
      :name => ci.name,
      :ci_display_id => ci.human_display_id,
      :ci_info => t("search.config_item.search_info", 
              :used_by => (ci.user.blank? ? "--" : ci.user.name),
              :location => (ci.location.blank? ? "--" : ci.location_name) ),
      :description => ci.description.blank? ? "" : ci.description,
      :ci_type_label => t(ci_type_to_asset_type("search.config_item.ci_type")),
      :ci_type => ci.ci_type_name,
      :ci_department_label => msp_content_change("search.config_item.department") ,
      :ci_department => (ci.department.blank? ? "-" : ci.department.name),
      :managed_by_label => t("search.config_item.managed_by"),
      :managed_by => (ci.agent.blank? ? "-" : ci.agent.name)
    }
  end

  def catalog_requested_item_json req_item
    sr = req_item.service_request
    return suggest_json(%{#{sr.es_highlight('subject')} (##{sr.human_display_id})},
      ticket_path(sr), sr) if @suggest
    {
      :id => req_item.id,
      :result_type => 'catalog_requested_item'.freeze,
      :sr_id => req_item.service_request_id,
      :sr_subject => h(req_item.service_request.subject),
      :item_name => h(truncate(req_item.item.name, :length => 250))
    }.merge!(sr_fields_for_requested_item(sr))
  end

  def catalog_requested_document_json(document)
    json = RequestedDocumentBlueprint.render_as_json(document, view: :list_view)
    json[:result_type] = 'requested_documents'
    json
  end

  def itil_department_json department
		client_name = department.workspace_name if Account.current.msp?
		path = Account.current.msp? ? "/a/clients/#{department.workspace_id}?current_tab=departments&selected_item=#{department.id}" : itil_department_path(department)
    return department_suggest_json(department, client_name, path) if @suggest
  	result_hsh = {
      id: department.id,
      result_type: 'itil_department'.freeze,
      department_name: department.es_highlight('name'),
      department_url: path
    }
    result_hsh[:department_head] = department.head.name if department.head
    result_hsh[:prime_user] = department.prime_user.name if department.prime_user
		result_hsh[:client] = department.workspace_name if Account.current.msp?
    result_hsh
  end

  def pom_purchase_order_json(purchase_order)
		return suggest_json(%{#{purchase_order.es_highlight('name')} (#{purchase_order.po_number})}, "/a/purchase_orders/" + (purchase_order.display_id.to_s), purchase_order) if @suggest
		result_hsh = {
				id: purchase_order.id,
				result_type: "purchase_order",
				name: h(purchase_order.name),
				avatar_url: user_avatar_url(purchase_order.user),
				created_by: purchase_order.user.name.to_s,
				purchase_order_path: "/a/purchase_orders/" + (purchase_order.display_id.to_s),
				purchase_order_display_id: purchase_order.po_number.to_s,
				created_by_info: t("search.purchase_order.created_by_info", created_by: purchase_order.user.name),
				status_label: t("search.purchase_order.status"),
				status: t("search.purchase_order.statuses.#{purchase_order.status_id}"),
				vendor_label: t("search.purchase_order.vendor"),
				vendor_name: purchase_order.vendor.name,
				total_cost_label: t("search.purchase_order.total_cost"),
				total_cost: current_account.currency_symbol + purchase_order.total_cost.to_s
		}
		result_hsh
  end

  def process_alert_results_suggest
    acknowledged_by_name(@result['alerts'])
    return if @result['alerts'].empty?
    @result_json[:results] << get_module_details('alerts') unless @suggest
    @result['alerts'].each_with_index do |alert, ind|
      break if ind == @size
      @result_json[:results] << alert_json(alert, alert["id"])
    end
    @result_json[:results] << get_result_data("alerts", @result['total_entries'], "alert")
  end

  def process_alert_results_spotlight
    return if @result_set.blank? || !@result_set.key?('alerts')
    acknowledged_by_name(@result_set['alerts'])
    @result_json[:results] << { heading: false } if @suggest
    @result_json ||= { results: [] }
    array = @result_set['alerts']
    array.each_with_index do |alert|
      @result_json[:results] << alert_json(alert, alert["id"]) if alert
    end
  end

  def alert_json(alert, id)
    subject = alert['subject']
    parsed_time = DateTime.parse(alert['created_at'])
    formatted_time = parsed_time.strftime("(%a, %-d %b %-l:%M %p)")
    return { result_type: 'alert', content: %{#{highlight_term(subject)} (#Alert-#{id})}, path: alert_path(id) } if @suggest
    {
      id: id,
      alert_path: alert_path(id),
      result_type: 'alert',
      avatar_url: alert_avatar_url(alert['source_name']),
      subject: highlight_term(subject),
      integration_name: alert['integration_name'],
      description: highlight_term(alert['description']),
      resource: alert['resource'],
      severity: alert['severity']&.titleize || '-',
      state: alert['state']&.titleize || '-',
      occurrence_time: "Created: #{time_ago_in_words(alert['created_at'])} ago #{formatted_time}",
      acknowledged_by: alert['acknowledged_by_name'] || '-'
    }
  end

  def process_device42_results_suggest
    return if @d42_result.blank?
    process_device42_devices
    process_device42_resources
    process_device42_assets
    process_device42_software_components
    process_device42_business_services
    process_device42_application_groups
    process_device42_application_components
    Rails.logger.info "Device42 process_device42_results_suggest: Final result_json size=#{@result_json[:results]&.size}"
  end

  private

  def process_device42_devices
    process_device42_module('devices', 'device') do |device|
      device42_device_json(device, device["device_id"])
    end
  end

  def process_device42_resources
    process_device42_module('resources', 'resource') do |resource|
      device42_resource_json(resource, resource["id"])
    end
  end

  def process_device42_assets
    process_device42_module('assets', 'asset') do |asset|
      device42_asset_json(asset, asset["asset_id"])
    end
  end

  def process_device42_software_components
    process_device42_module('softwarecomponents', 'software_component') do |component|
      device42_software_component_json(component, component["id"])
    end
  end

  def process_device42_business_services
    process_device42_module('businessservices', 'business_service') do |service|
      device42_business_service_json(service, service["businessapp_id"])
    end
  end

  def process_device42_application_groups
    process_device42_module('applicationgroups', 'application_group') do |app_group|
      device42_application_group_json(app_group, app_group["affinity_group_id"])
    end
  end

  def process_device42_application_components
    process_device42_module('applicationcomponents', 'application_component') do |app_comp|
      device42_application_component_json(app_comp, app_comp["appcomp_id"])
    end
  end

  public

  def device42_module_details(type)
    headings = {
      'devices' => 'Devices',
      'resources' => 'Resources',
      'assets' => 'Assets',
      'software_models' => 'Software Models',
      'business_services' => 'Business Services',
      'application_groups' => 'Application Groups',
      'application_components' => 'Application Components'
    }
    { module_type: type, heading: headings[type] || type.titleize }
  end

  def device42_device_json(device, id)
    name = device['name']
    return { result_type: 'device', content: %{#{highlight_term(name)} (#Device-#{id})}, path: device42_device_path(id) } if @suggest
    {
      id: id,
      device_path: device42_device_path(id),
      result_type: 'device',
      name: highlight_term(name),
      type: device['type']&.titleize || '-',
      asset_no: device['asset_no'] || '-',
      serial_no: device['serial_no'] || '-',
      workspace_id: device['workspace_id'],
      used_by: get_user_name(device['user_id']),
      managed_by: get_agent_name(device['agent_id']),
      avatar_url: itam_avatar_url(device['user_id'])
    }
  end

  def device42_resource_json(resource, id)
    name = resource['resource_name']
    return { result_type: 'resource', content: %{#{highlight_term(name)} (#Resource-#{id})}, path: device42_resource_path(id) } if @suggest
    {
      id: id,
      resource_path: device42_resource_path(id),
      result_type: 'resource',
      name: highlight_term(name),
      type: resource['vendor_resource_type'] || '-',
      workspace_id: resource['workspace_id'],
      used_by: get_user_name(resource['user_id']),
      managed_by: get_agent_name(resource['agent_id']),
      avatar_url: itam_avatar_url(resource['user_id'])
    }
  end

  def device42_asset_json(asset, id)
    name = asset['name']
    return { result_type: 'asset', content: %{#{highlight_term(name)} (#Asset-#{id})}, path: device42_asset_path(id) } if @suggest
    {
      id: id,
      asset_path: device42_asset_path(id),
      result_type: 'asset',
      name: highlight_term(name),
      type: asset['type'] || asset['service_level'] || '-',
      asset_no: asset['asset_no'] || '-',
      serial_no: asset['serial_no'] || '-',
      workspace_id: asset['workspace_id'],
      impact: asset['impact'],
      status: asset['service_level'],
      avatar_url: itam_avatar_url(asset['user_id'])
    }
  end

  def device42_software_component_json(component, id)
    name = component['name']
    return { result_type: 'software_component', content: %{#{highlight_term(name)} (#SoftwareComponent-#{id})}, path: device42_software_path(id) } if @suggest
    {
      id: component['id'],
      software_component_path: device42_software_path(id),
      result_type: 'software_component',
      name: highlight_term(name),
      type: component['software_type'] || '-',
      workspace_id: component['workspace_id'] || nil,
      category: component['category'],
      licensing_model: component['licensing_model'],
      vendor: component['vendor'],
      avatar_url: itam_avatar_url(component['user_id'])
    }
  end

  def device42_business_service_json(service, id)
    name = service['name']
    return { result_type: 'business_service', content: %{#{highlight_term(name)} (#BusinessService-#{id})}, path: device42_business_service_path(id) } if @suggest
    {
      id: id,
      business_service_path: device42_business_service_path(id),
      result_type: 'business_service',
      name: highlight_term(name),
      type: service['type'] || '-',
      workspace_id: service['workspace_id'] || nil,
      category: service['category'],
      description: service['description'],
      service_level_name: service['service_level_name'],
      impact: service['impact'],
      tags: service['tags'],
      avatar_url: itam_avatar_url(service['user_id'])
    }
  end

  def device42_application_group_json(app_group, id)
    name = app_group['name']
    return { result_type: 'application_group', content: %{#{highlight_term(name)} (#ApplicationGroup-#{id})}, path: device42_application_group_path(id) } if @suggest
    {
      id: id,
      application_group_path: device42_application_group_path(id),
      result_type: 'application_group',
      name: highlight_term(name),
      workspace_id: app_group['workspace_id'] || nil,
      tags: app_group['tags'],
      groups: app_group['groups'],
      avatar_url: itam_avatar_url(app_group['user_id'])
    }
  end

  def device42_application_component_json(app_comp, id)
    name = app_comp['name']
    return { result_type: 'application_component', content: %{#{highlight_term(name)} (#ApplicationComponent-#{id})}, path: device42_application_component_path(id) } if @suggest
    {
      id: id,
      application_component_path: device42_application_component_path(id),
      result_type: 'application_component',
      name: highlight_term(name),
      type: app_comp['type'] || '-',
      workspace_id: app_comp['workspace_id'] || nil,
      vendor: app_comp['vendor'],
      version: app_comp['version'],
      device: app_comp['device'],
      avatar_url: itam_avatar_url(app_comp['user_id'])
    }
  end
  def journey_json(journey_request)
    title = journey_request.title
    requested_for = journey_request.requested_for&.name || '-'
    human_display_id = journey_request.human_display_id
    return { result_type: 'journey_request', content: %{#{highlight_term(title)} (#{human_display_id})}, path: journey_request_path(journey_request.display_id) } if @suggest # type should be singular for suggestion
    {
      id: journey_request.id,
      display_id: journey_request.display_id,
      journey_request_path: journey_request_path(journey_request.display_id),
      result_type: 'journey_request', # this is needed for rendering template should be singular
      avatar_url: journey_request.requester&.avatar_url,
      title: h(title),
      status: t("search.journey_request.status.#{journey_request.status.downcase}"),
      created_at: journey_request.created_at,
      assigned_activities: journey_request.assigned_activities,
      owner: [journey_request.group&.name, journey_request.owner&.name || "-"].compact.join(" / "),
      requester: journey_request.requester&.name,
      human_display_id: human_display_id,
      status_label: t("search.journey_request.status.label"),
      owner_label: t("search.journey_request.owner"),
      journey_request_info: t("search.journey_request.requesters_info",
							requester: "<span class='muted'>#{journey_request.requester&.name}</span>",
              request_for: "<span class='muted'>#{requested_for}</span>")
    }
  end

	private

  def process_device42_module(data_key, module_type)
    return if @d42_result[data_key].blank?
    items = @d42_result[data_key]
    Rails.logger.info "Device42 process_device42_results_suggest: Processing #{items.size} #{data_key}"
    add_module_header(data_key)
    process_items(items) { |item| yield(item) }
    add_module_footer(data_key, module_type, items.size)
  end

  def add_module_header(data_key)
    return if @suggest
    module_name = d42_data_key_to_module_name(data_key)
    @result_json[:results] << device42_module_details(module_name)
  end

  def d42_data_key_to_module_name(data_key)
    {
      'softwarecomponents' => 'software_models',
      'businessservices' => 'business_services',
      'applicationgroups' => 'application_groups',
      'applicationcomponents' => 'application_components'
    }[data_key] || data_key
  end

  def process_items(items)
    index = 0
    while index < items.size
      break if index == @size
      item = items[index]
      result = yield(item)
      @result_json[:results] << result
      index += 1
    end
  end

  def add_module_footer(data_key, module_type, items_size)
    count = @d42_result[:device_counts]&.[](data_key) || items_size || 0
    if suggest_with_items?(items_size)
      add_view_all_result(data_key, module_type, count)
    else
      add_result_data(data_key, module_type, count)
    end
  end

  def suggest_with_items?(items_size)
    @suggest && items_size > 0
  end

  def add_view_all_result(data_key, module_type, count)
    url_key = d42_data_key_to_module_name(data_key)
    @result_json[:results] << {
      module_total: count,
      result_type: "view_all",
      module_url: "/search/#{url_key}",
      term: @search_key,
      module_type: module_type
    }
  end

  def add_result_data(data_key, module_type, count)
    return if @suggest
    result_key = d42_data_key_to_module_name(data_key)
    @result_json[:results] << get_result_data(result_key, count, module_type)
  end

  def task_view_url(task)
  	module_name = parent_module(task)
  	"/a/tasks/view/all_#{module_name}_tasks?parent_id=#{parent_id(task)}&task_id=#{task.display_id}&task_type=#{module_name}"
  end

  def parent_module(task)
  	task.taskable_type.demodulize.underscore
  end

  def parent_id(task)
  	task.taskable_display_id
  end

  def parent_mod_data(task)
  	task.taskable
  end

  def highlight_term(text)
    return text if text.nil? || @search_key.blank?
    terms_to_highlight = @search_key.split(/\s+/).map { |term| Regexp.escape(term) }
    regex = Regexp.new(terms_to_highlight.join('|'), Regexp::IGNORECASE)
    text.gsub(regex) { |match| "<span class='highlight'>#{match}</span>" }
  end

  def alert_path(id)
    '/a/alerts/' + (id.to_s)
  end

  def device42_device_path(id)
    "/itam/core/device/#{id}"
  end

  def device42_resource_path(id)
    "/itam/core/resource/#{id}"
  end

  def device42_asset_path(id)
    "/itam/core/asset/#{id}"
  end

  def device42_software_path(id)
    "/itam/core/software/#{id}"
  end

  def device42_business_service_path(id)
    "/itam/core/businessservice/#{id}"
  end

  def device42_application_group_path(id)
    "/itam/core/applicationgroup/#{id}"
  end

  def device42_application_component_path(id)
    "/itam/core/appcomp/#{id}"
  end

  def journey_request_path(id)
    '/a/journeys/requests/' + (id.to_s)
  end

  def itam_avatar_url(user_id)
    return nil if user_id.blank?
    user = User.find_by(id: user_id)
    user_avatar_url(user) if user.present?
  end

  def acknowledged_by_name(alerts)
    acknowledged_ids = alerts.map { |alert| alert['acknowledged_by'] }.compact.uniq
    acknowledged_users = User.name_only.where(id: acknowledged_ids).each_with_object({}) { |user, hsh| hsh[user.id] = user.name }
    alerts.each do |alert|
      alert['acknowledged_by_name'] = acknowledged_users[alert['acknowledged_by']]
    end
  end

	def suggest_json content, path, result
		{
      result_type: get_module_type(result),
      content: content,
      path: path
    }
  end

	def ticket_path(ticket)
		helpdesk_ticket_path(ticket)
	end

	def solution_path(article)
		"/a/solutions/articles/#{article.id}"
	end

	def solution_folder_path(article)
		"/a/solutions/categories/#{article.folder.category_id}/folders/#{article.folder_id}"
	end

	def config_item_path(ci)
    cmdb_item_path(ci)
  end

  def get_module_type(object)
    return 'purchase_order' if object.is_a?(Pom::PurchaseOrder)
    return 'helpdesk_ticket' if object.is_a?(Helpdesk::ArchivedDB::Ticket)
    return 'journey_request' if object.is_a?(Journey) # type should be singular for suggestion
    return 'itil_task' if Account.current.itsm_task_search? && object.is_a?(Itil::ItTask)
    (object.is_a?(User) && object.agent?) ? 'agent' : object.class.name.gsub('::', '_').downcase
   end

  def subject_with_display_id(model)
    %{#{model.es_highlight('subject')} (##{model.display_id})}
	end

	def client_suggest_content(client)
		%{#{client.es_highlight('name')} (##{client.human_display_id})}
	end

	def client_path(client)
		"/a/clients/" + client.display_id.to_s
	end

	def client_module_info(client)
		strategy = client.workspace_strategy
		location = strategy&.primary_location
		address  = location&.address

		details = {
			I18n.t('clients.primary_location') => location&.name || '--',
			I18n.t('cmdb.location.city')       => address&.city || '--',
			I18n.t('cmdb.location.country')    => address&.country || '--',
			I18n.t('search.postal_code')       => address&.zipcode || '--'
		}

		details.map do |label, value|
			"#{label}: <span class='emphasize'>#{value}</span>"
		end.join(" <hr/> ")
	end

	def client_primary_contact(client)
		client.workspace_strategy&.primary_contact_name || ''
	end

	def client_status(client)
		(client.state == 1) ? "active" : "inactive"
	end

	def location_suggest_json(location, path)
		content = if WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed')
			"#{location.es_highlight('name')} (##{location.id})-(#{location.workspace_name})"
		else
			"#{location.es_highlight('name')} (##{location.id})"
		end

		suggest_json(content, path, location)
	end

	def user_suggest_content(user)
		if WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed')
			"#{user.es_highlight('name')} - #{user.email} -(#{user.workspace_name})"
		else
			"#{user.es_highlight('name')} - #{user.email}"
		end
	end

	def department_suggest_json(department, client_name, path)
		content = if WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed')
			"#{department.es_highlight('name')}-(#{client_name})"
		else
			"#{department.es_highlight('name')}"
		end

		suggest_json(content, path, department)
	end

	def get_user_name(user_id)
		return "-" if user_id.blank?
		begin
			user = User.find(user_id)
			user.name
		rescue ActiveRecord::RecordNotFound
			"-"
		end
	end

	def get_agent_name(agent_id)
		return "-" if agent_id.blank?
		begin
			agent = User.find(agent_id)
			agent.name
		rescue ActiveRecord::RecordNotFound
			"-"
		end
	end
end
