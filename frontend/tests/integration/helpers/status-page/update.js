import { t } from 'ember-intl/test-support';
import moment from 'moment';

import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

const statusUpdateParentTypesConfig = {
	1: {
		modelName: 'status-incident',
		modelKey: 'incident',
		mirageSchemaKey: 'statusIncidents'
	},
	2: {
		modelName: 'status-maintenance',
		modelKey: 'maintenance',
		mirageSchemaKey: 'statusMaintenances'
	}
}

/**
 * Creates Mirage records of status updates
 *
 * @param { Number } itemsCount Number of status updates to create
 * @param { Number } parentId ID of the status incident or status maintenance
 * @param { Object } options
 *
 * options: {
 * 	type: 1 || 2; 1 => Incident and 2 => Maintenance
 * }
 */
const createUpdates = function(itemsCount, parentId, options = { type: 1 }) {
	const schema = this.server.schema,
		{ modelKey, mirageSchemaKey } = statusUpdateParentTypesConfig[options.type],
		parentMR = schema[mirageSchemaKey].find(parentId),
		userData = AgentsGroups.agents[0],
		user = this.server.create('agent', userData);

	let statusUpdateData = {
		user,
		[modelKey]: parentMR
	}
	this.server.createList('status-update', itemsCount, statusUpdateData);
}

/**
 * Returns the user info of the status update
 * @param { Object } updateMR Status update Mirage record
 * @param { Object } userMR Status Update's User Mirage record
 * @param { Boolean } isForgottenUser If user is a forgotten or not
 * @returns String
 */
const getUpdateUserInfo = (updateMR, userMR, isForgottenUser = false) => {
	const profileLink = `/users/${updateMR.userId}`;
	return t('fs.status_page.tickets.widget.update.incident_updated_by', {
		user: isForgottenUser ? t('collab_widget.email.forgotten_user_text') : userMR.displayName,
		date: moment(updateMR.postedOn).format('MMM DD hh:mm A'),
		attr: `href="${profileLink}" target="_blank" rel="noopener noreferrer"`
	});
}

export {
	createUpdates,
	getUpdateUserInfo
}
