module AuditLogsTestHelper
	def get_job_id
		{ job_id: "abcd-abcd-abcd-abcd" }
	end

	def get_audit_res(workspace_id = nil)
		data = {
						'time': 1554045404142,
						'actor_type': 0,
						'actor_id': 1,
						'actor_name': 'test',
						'object_type': 'change_field',
						'object_id': 80,
						'object_name': 'test',
						'action': 'Delete',
						'ip_address': '127.0.0.1',
						'changes': ['<p>test</p>']
		}
		data[:'workspace'] = workspace_data(workspace_id) if workspace_id
		{
				'data': [data],
				'next_page_token': '12345'
		}
	end

  def workspace_data(workspace_id)
		{ workspace_id: workspace_id,
			workspace_name: 'primary_workspace',
			workspace_logo: nil,
			logo_id: 7,
			logo_icon: 'ws-icon-2'
		}
	end

	def get_dropdown_values(is_agent_filter = false)
		users = []
		if !is_agent_filter
			system_user = Account.current.system_user_from_cache
			users.push([system_user.id, system_user.name])
		end
		users.concat(Account.current.agents_from_cache.collect { |au| [is_agent_filter ? au.id : au.user.id, au.name] })
		users.concat(Account.current.deactivated_agents_from_cache.collect { |au| [is_agent_filter ? au.id : au.user.id, au.user.deactivated_name] })
		users
	end

end