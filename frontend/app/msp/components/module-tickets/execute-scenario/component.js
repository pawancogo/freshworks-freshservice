import ExecuteScenarioComponent from 'freshservice/components/module-tickets/execute-scenario/component';

export default class MSPExecuteScenarioComponent extends ExecuteScenarioComponent {
	
	get defaultQueryParams() {
		return { workspace_id: this.workspaceId };
	}
}
