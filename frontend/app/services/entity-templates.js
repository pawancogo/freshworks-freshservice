import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';

export default class EntityTemplatesService extends Service {
	@storageFor('entity-templates') recentTemplatesCache;

	@service currentAccount;
	@service currentUser;

	get isTemplatesFeatureEnabled() {
		return this.currentAccount.hasFeature('form_templates');
	}

	_getTemplateModuleLSKey(entityName) {
		return `${entityName}::${this.currentAccount.id}::${this.currentUser.userId}`;
	}

	_removeItem(templateModelName, templateIdToBeRemoved) {
		const recentTemplates = this.getRecentTemplates(templateModelName);
		const index = recentTemplates.findIndex(templateId => templateId === templateIdToBeRemoved.toString())
		if (index !== -1) {
			recentTemplates.splice(index, 1);
		}
		return recentTemplates;
	}

	getRecentTemplates(templateModelName) {
		let recentTemplateLStorageKey = this._getTemplateModuleLSKey(templateModelName);
		let value = this.recentTemplatesCache.get(recentTemplateLStorageKey) || [];
		value = typeof value === 'string' ? JSON.parse(value) : value;
		return value;
	}

	addToRecentTemplates(templateModelName, mostRecentTemplate) {
		let mostRecentTemplateId = mostRecentTemplate.id;
		let recentTemplateLStorageKey = this._getTemplateModuleLSKey(templateModelName);
		// First remove the template from cache if it is already present and then unshift to first position
		let recentTemplates = this._removeItem(templateModelName, mostRecentTemplateId);
		recentTemplates.unshift(mostRecentTemplateId);
		// Only top 3 recent templates are being cached and displayed in UI, no backend persistence involved.
		this.recentTemplatesCache.set(recentTemplateLStorageKey, recentTemplates.slice(0, 3));
	}

	removeRecentTemplate(templateModelName, templateIdToBeRemoved) {
		let recentTemplateLStorageKey = this._getTemplateModuleLSKey(templateModelName);
		let recentTemplates = this._removeItem(templateModelName, templateIdToBeRemoved);
		this.recentTemplatesCache.set(recentTemplateLStorageKey, recentTemplates.slice(0, 3));
	}
}
