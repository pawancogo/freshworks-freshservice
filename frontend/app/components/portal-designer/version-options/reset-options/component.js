import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';
import { RESET_OPTIONS_MAP, TRY_IT_OUT_RESET_OPTIONS } from 'freshservice/constants/portal-designer/reset-options';

import { getOwner } from '@ember/application';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import EmberObject from '@ember/object';
export default class ResetOptionsComponent extends Component {
	@service('portal-builder') builder;
	@service flashMessages;
	@service intl;
	pageConstants = PAGE_SWITCHER_SECTIONS(this.intl);
	resetOptionsMap = RESET_OPTIONS_MAP(this.intl);
	tryItOutResetOptions = TRY_IT_OUT_RESET_OPTIONS(this.intl);
	selected = EmberObject.extend({
		resetOption: null
	}).create(getOwner(this).ownerInjection());

	constructor(){
		super(...arguments);
		if(this.builder.currentModel.supportV1) {
			this.selected.resetOption = 'reset-all-to-default';
		}
	}
	get resetOptions(){
		if(this.builder.currentModel.supportV1) return [];
		if(this.builder.currentModel.tryItOut) return this.tryItOutResetOptions;
		var filtered = deepCloneNestedObject(this.resetOptionsMap);
		if(!this.showResetPageToLastPublished){
			filtered = filtered.filter(option => !(option['id'] === 'reset-page-to-last-published'));
		}
		return filtered;
	}
	get showResetPageToLastPublished(){
		return this.args.page === 'home-page-designer' || this.pageConstants.PATH_API_CONSTANTS[this.args.page]
	}
	get isDraft() {
		return this.builder.currentModel.draft;
	}
	get isSubmitDisabled(){
		return !this.builder.currentModel.supportV1 && !this.selected.get('resetOption');
	}
	@task(function* (){
		const selectedOption = this.selected.get('resetOption')
		switch(selectedOption){
			case 'reset-page-to-last-published':
				yield this.resetPageToLastPublished.perform();
				break;
			case 'reset-all-to-last-published':
				yield this.resetAllToLastPublished.perform();
				break;
			case 'reset-all-to-default':
				yield this.resetAllToDefault.perform();
				break;
			case 'reset-to-initial':
				yield this.resetToInitialVersion.perform();
				break;
		}
		this.flashMessages.success(this.intl.t('portal_designer.reset_successful'));
		this.args.toggleResetModal();
		window.location.reload(); // TEMP: avoid full reload
	}).drop() onDone;

	@task(function* (){
		yield this.builder.currentModel.destroyRecord({adapterOptions: {portal_id: this.builder.currentModel.portal_id}});
		
	}).drop() resetAllToLastPublished;

	@task(function* (){
		yield this.builder.currentModel.reset({ portal_id: this.builder.currentModel.portal_id, to: 'default' });
	}).drop() resetAllToDefault;

	@task(function* (){
		yield this.builder.currentModel.reset({ portal_id: this.builder.currentModel.portal_id, to: 'try_it_out_initial_version' });
	}).drop() resetToInitialVersion;

	@task(function* (){
		let page_and_type = (this.pageConstants.PATH_API_CONSTANTS[this.args.page] && this.pageConstants.PATH_API_CONSTANTS[this.args.page].split('.')) || ['pages', this.args.page];
		let page = page_and_type[1];
		let type = page_and_type[0];
		let body =  { portal_id: this.builder.currentModel.portal_id, to: 'last_published' };
		body[type] = page;
		yield this.builder.currentModel.reset(body);
	}).drop() resetPageToLastPublished;
}
