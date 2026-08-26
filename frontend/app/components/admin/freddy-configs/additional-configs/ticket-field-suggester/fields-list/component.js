import Component from '@glimmer/component';
import { TRAINING_STATUS } from 'freshservice/constants/admin/tfs-constants';

export default class TFSFieldsListComponent extends Component {
	get sortedFields() {
		return this.args.fields.slice().sort((a, b) => {
			// Sort by `default_field`, with true first
			if (a.default_field !== b.default_field) {
				return a.default_field ? -1 : 1;
			}

			// Sort by `tfs_config.training_status` order
			const statusOrder = {
				[TRAINING_STATUS.COMPLETED]: 1,
				[TRAINING_STATUS.IN_PROGRESS]: 2,
				[TRAINING_STATUS.FAILED]: 3
			};

			// Normalize null training statuses to `IN_PROGRESS`
			const statusA = a.tfs_config.training_status || TRAINING_STATUS.IN_PROGRESS;
			const statusB = b.tfs_config.training_status || TRAINING_STATUS.IN_PROGRESS;

			return statusOrder[statusA] - statusOrder[statusB];
		});
	}
}
