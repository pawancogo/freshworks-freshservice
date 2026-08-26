import UiComponentsCommonModuleMergeEntitiesComponent from 'freshservice/components/ui-components/common-module/merge-entities/component';

export default class MspUiComponentsCommonModuleMergeEntitiesComponent extends UiComponentsCommonModuleMergeEntitiesComponent {
    get workspaceId() {
        const primaryEntity = this.selectedEntities.findBy('displayId', this.primaryEntity);
		return primaryEntity?.workspace?.id;
	}

    get workspaceEntitiesValidationFailed() {
		return this.config.module === 'ticket' && this.hasCrossWorkspaceEntities(this.selectedEntities);
	}

	hasCrossWorkspaceEntities(entities) {
		if (entities.length === 0) {
			return true;
		}

		const firstWorkspaceId = entities[0].workspace?.id;
		return !entities.every(entity => entity.workspace?.id === firstWorkspaceId);
	}
}