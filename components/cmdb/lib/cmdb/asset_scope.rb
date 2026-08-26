module Cmdb::AssetScope
	SCOPE_MODULES = {"Cmdb::ConfigItem" => :asset, "Cmdb::Contract" => :contract}.deep_freeze

	def self.included(base)
		base.class_eval do
			scope :permissible, -> (user, privilege = :view_ci) {
				if name == 'Cmdb::ConfigItem'
					asset_privilege = privilege || :view_ci
					return where('') if RequestStore.store[:channel_api] # Skipping PermissibleQuery here for channel APIs from Device42 integration
					query = Workspace::PermissibleQuery::Assets.build(user, SCOPE_MODULES[name], asset_privilege)
					query.blank? ? none : where(query)
				elsif name == "Cmdb::Contract"
					query = Workspace::PermissibleQuery::Contracts.build(user)
					where(query)
				end
			}

			def self.agent_permission user
				user_id = user.id
				scope = user.agent.find_scope(SCOPE_MODULES[name], true)
				priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[SCOPE_MODULES[name]]
				if scope.eql?(:group)
					if name == "Cmdb::Contract"
						["(group_id in (?) OR cmdb_contract_renewals.requester_id = ?) and history_type = ? ", user.privileged_groups(priv), user_id, "1"]
					elsif name == "Cmdb::ConfigItem"
						["group_id in (?) OR agent_id = ? ", user.privileged_groups(priv), user_id]
					end
				elsif scope.eql?(:assigned)
					if name == "Cmdb::Contract"
						{'cmdb_contract_renewals.requester_id': user_id}
					elsif name == "Cmdb::ConfigItem"
						{ agent_id: user_id }
					end
				end
			end
		end
	end
end
