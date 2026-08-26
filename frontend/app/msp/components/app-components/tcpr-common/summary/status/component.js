import AppComponentsTcprCommonSummaryStatusComponent from 'freshservice/components/app-components/tcpr-common/summary/status/component';

export default class MSPTcprCommonSummaryStatusComponent extends AppComponentsTcprCommonSummaryStatusComponent {

	get showWorkspaceDetails() {
		return this.args.module !== 'ticket';
	}
}
