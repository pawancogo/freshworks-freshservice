import TCPRListComponent from 'freshservice/Class/components/tcpr/list';

import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/releases/table-config';

export default class ModuleReleasesListComponent extends TCPRListComponent {
	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			tableConfig: TABLE_CONFIG,
			abilities: {
				canView: ['view_releases'],
				canPerformBulkAction: ['edit_releases', 'delete_releases', 'move_releases'],
				canEdit: ['edit_releases'],
				canDelete: ['delete_releases'],
				canCreateAndUpdateView: ['view_releases'],
			},
			scopedAbilities: {},
			options: {
				showRtsAutoRefreshNotifications: false,
				exportUnsupportedViews: ['deleted'],
				bannerSupportedViews: ['deleted'],
				tablePaddingRequiredViews: ['deleted'],
			}
		};

		super(opts, ...arguments);
	}
}
