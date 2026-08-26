import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { calculateDropdownField } from 'freshservice/utils/common';
import { SERVICE_VIEW_TRASH } from 'freshservice/constants/services/view-config';

export default class ModuleAmsServicesListStatusCellComponent extends Component {

	@tracked modelSchema = null;
	@tracked healthOptions = null;
	@tracked healthId = null;

	@service store;
	@service currentUser;
	@service('services') servicesService;

	@reads('args.row') modelSchema;

	get isTrashView() {
		return this.selectedView.id === SERVICE_VIEW_TRASH;
	}

	get selectedView() {
		return this.servicesService.getActiveViewModel();
	}

	get canManageCI() {
		return this.servicesService.canScopeManageAsset(this.args.row);
	}

	@(task(function* () {
		const serviceTypeModel =  yield this.servicesService.getServiceAsset.perform();
		this.healthId = `health_${serviceTypeModel.id}`;
		this.healthOptions = yield this.servicesService.getHealthFieldOptions.perform();
	}).restartable()) loadTypefields;

	@action
	calculatePosition(trigger,content) {
		return calculateDropdownField(trigger, content, this.isRtl, 0);
	}

	@action
	didInsert() {
		this.loadTypefields.perform();
	}

	@action
	onStatusChange(option, dropdown) {
		this.modelSchema.typeFields = { ...this.modelSchema.typeFields };
		this.modelSchema.typeFields[this.healthId] = option[1];
		this.modelSchema.save();
		dropdown.actions.close();
	}
}
