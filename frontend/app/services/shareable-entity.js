import Service, { inject as service } from '@ember/service';

// Ability required to remove sharer from shared entity
const EntityScopedAbilityToRemoveSharer = {
	ticket: ['edit_ticket_properties']
};

// Ability required to add new sharer for the entity
const EntityScopedAbilityToAddSharer = {
	ticket: ['edit_ticket_properties']
};

export default class ShareableEntityService extends Service {
	@service currentUser;


	isSharedWithoutModuleAccess(entity, moduleAccessAbilities) {
		return entity?.isShared && !this.currentUser.hasScopedAbilities(moduleAccessAbilities, entity);
	}

	canRemoveSharer(entity, entityName) {
		return this.currentUser.hasScopedAbilities(EntityScopedAbilityToRemoveSharer[entityName], entity);
	}

	canAddNewSharer(entity, entityName) {
		return this.currentUser.hasScopedAbilities(EntityScopedAbilityToAddSharer[entityName], entity);
	}
}
