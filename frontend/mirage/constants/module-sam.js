const MANAGE_CI_STUB_USER = {
	privileges: ["manage_ci", "view_manage"]
}

const VIEW_CI_STUB_USER = {
	privileges: ["view_manage"]
}

const PRIVILEGED_WORKSPACE_STUB_USER = {
	userData: {
		privileged_workspaces: {
			manage_ci: [8, 11, 9, 12, 23],
		},
		unaccessible_workspace_ids: []
	},
	privileges: ["manage_ci" , "view_ci", "export_ci"]
}

const ESM_FLAG_MULTI_WORKSPACE = {
  isMultiWorkspaceMode: true,
  isSingleWsMode: false,
  temp_features: []
}

const ESM_FLAG_SINGLE_WORKSPACE = {
  isMultiWorkspaceMode: false,
  isSingleWsMode: true,
  temp_features: []
}

const MULTI_WORKSPACE_WITH_SUBSCRIPTION = {
  isMultiWorkspaceMode: true,
  subscription:{
    subscription_plan: 'Starter'
  },
  isSingleWsMode: false
}

const SINGLE_WORKSPACE_WITH_SUBSCRIPTION = {
  isMultiWorkspaceMode: false,
  subscription:{
    subscription_plan: 'Starter'
  }
}

export {
  MANAGE_CI_STUB_USER,
  VIEW_CI_STUB_USER,
  PRIVILEGED_WORKSPACE_STUB_USER,
  ESM_FLAG_MULTI_WORKSPACE,
  ESM_FLAG_SINGLE_WORKSPACE,
  MULTI_WORKSPACE_WITH_SUBSCRIPTION,
  SINGLE_WORKSPACE_WITH_SUBSCRIPTION
}