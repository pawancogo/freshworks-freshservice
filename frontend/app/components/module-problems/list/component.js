import TCPRListComponent from 'freshservice/Class/components/tcpr/list';
import { action, set } from '@ember/object';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/problems/table-config';

export default class ModuleProblemsListComponent extends TCPRListComponent {
	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			tableConfig: TABLE_CONFIG,
			abilities: {
				canView: ['view_problems'],
				canPerformBulkAction: ['edit_problems', 'delete_problems', 'move_problems'],
				canEdit: ['edit_problems'],
				canDelete: ['delete_problems'],
				canCreateAndUpdateView: ['view_problems'],
			},
			scopedAbilities: {},
			options: {
				exportUnsupportedViews: ['deleted'],
				bannerSupportedViews: ['deleted'],
				tablePaddingRequiredViews: ['deleted'],
			}
		};

		super(opts, ...arguments);
	}

	@action
	openBulkActionsFailedEntityModal(){
		this.updateModal("bulkActionsFailedEntityModal", true);
	}

	@action
	updateModal(...params) { // [attr, value]
		set(this, params[0], params[1]);
	}
}
