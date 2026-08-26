import { pluralize } from 'ember-inflector';

const processChangesData = (data) => {
	data.changes = data.changes.map((entity) => {
		return {
			...entity,
			status_name_text: entity.status_name,
		};
	});
}

const generateAssociationsPermissions = ({ parentModel, currentUser }) => {
	let viewReleases = currentUser.hasAbility('view_releases');
	let editReleases = currentUser.hasAbility('edit_releases');
	let createOrManageRelease = currentUser.hasAbilities(['create_releases', 'manage_releases']);
	let scopedEditEntity = currentUser.hasScopedAbilities(['edit_releases'], parentModel);

	return {
		viewChanges: currentUser.hasAbility('view_changes'),
		viewReleases,
		editReleases,
		createOrManageRelease,
		scopedEditEntity
	}
}

const generateAssociationsConfig = ({ intl, parentModel, permissions }) => {
	let baseConfig = {
		moduleName: 'release',
		parentModel,
		entityUrl(entity, subModuleName) {
			return `/a/${pluralize(subModuleName)}/${entity.id}`;
		}
	}

	return [
		{
			...baseConfig,
			subModuleName: 'change',
			subModuleType: null,
			isLink: false,
			testId: 'change-form',
			linkConfig: {},
			subModuleConfig: {
				list: { adapterOptions: { url: `releases/${parentModel.id}/changes?filter=list` } }
			},
			associateConfig: {
				url: `releases/${parentModel.id}/changes/associate`,
				key: 'item_ids',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `releases/${parentModel.id}/changes/${subModel.id}`;
				}
			},
			multiple: true,
			queryParams: { per_page: 50 },
			urlBasePath: '/a/changes',
			processData: processChangesData,
			// translations
			modalTitle: intl.t(`fs.common.modules.associations.release_change_modal_title_associate_entities`),
			label: intl.t('fs.common.modules.associations.existing_change'),
			cardTitle: intl.t('fs.modules.change'),
			cardTitleMultiple: intl.t('fs.modules.changes'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_change'),
			// permissions
			canShowInDropdown: true,
			canCreate: false,
			canLinkExisting: true,
			showCardDetailInfo: true,
			showCardLink: permissions.viewChanges,
			showDeleteBtn: permissions.viewChanges && permissions.editReleases,
			renderAsCard: true,
			confirmationModalConfigs: {
				warningTitle: 'fs.changes.blackout_window_conflict_warning_title',
				warningMessage: 'fs.changes.blackout_window_warning_msg_name'
			}
		}
	]
}

export { generateAssociationsConfig, generateAssociationsPermissions };
