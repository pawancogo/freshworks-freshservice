import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from "@ember/object";
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { reads, alias } from 'macro-decorators';

export default class MultiSelectPagination extends Component {

    @service store;
    @service flashMessages;
    @service intl;

    @reads('args.objects') objects;
    @reads('args.meta') meta;
    @reads('args.showCancelPopup') showCancelPopup;

    @alias('args.selectedObjects') selectedObjects;
    @alias('args.disabledObjects') disabledObjects;

    @tracked searchText = '';
    @tracked canClose;
    @tracked dropdownDOMRef = null;
    @tracked tempSelectedObjects = A([]);
    @tracked page = 1;
    @tracked isSelectAll = false;
    @tracked indeterminateSelection = false;
    @tracked showCancelDialog = false;

    get perPage() {
        return this.args.perPage || 30;
    }

    get moduleName() {
        return this.args.moduleName || 'object';
    }

    unCheckAll() {
        set(this, 'indeterminateSelection', false);
        set(this, 'isSelectAll', false);
        this.tempSelectedObjects = A([]);
    }

    initObjects() {
        this.page = 1;
        this.unCheckAll();
    }

    @action
	registerAPIBasicDropDown(dropdown) {
		if (dropdown) {
			this.dropdownDOMRef = dropdown;
		}
	}

    @action
    onObjectSelect(object, event) {
        if(event.target?.checked) {
            this.tempSelectedObjects.pushObject(object);
        }
        else {
            this.tempSelectedObjects.removeObject(object);
        }
        if(this.isSelectAll) {
            this.indeterminateSelection = (this.tempSelectedObjects.length < this.perPage)
        }
        this.args.onSelect?.(object);
    }

    @action
    onSelectAll(event) {
        this.isSelectAll = event.target?.checked;
        const remainingObjects = A([...this.objects.toArray()]?.filter(object => !this.selectedObjects.any(selected => selected.id == object.id)));
        set(this, 'tempSelectedObjects', this.isSelectAll ? remainingObjects : A([]));
        this.indeterminateSelection = false;
        this.args.onSelectAll?.();
    }

    @action
    onPageChange(page) {
        this.page = page;
        this.unCheckAll();
        this.args.onPageChange?.(page);
    }

    @action
    onClose() {
        if(!this.canClose) {
            return false;
        }
        this.args.onClose?.();
    }

    @action
    onOpen() {
        this.initObjects();
        this.args.onOpen?.();
    }

    @action
    onCancel() {
        if(this.showCancelPopup && this.tempSelectedObjects.length) {
            this.showCancelDialog = true;
        }
        else {
            this.cancelAction();
        }
    }

    @action
    cancelAction() {
        this.initObjects();
        this.canClose = true;
		this.dropdownDOMRef.actions.close();
        this.args.onCancel?.();
    }

    @action
    onSave() {
        this.selectedObjects.pushObjects(this.tempSelectedObjects);
        this.canClose = true;
		this.dropdownDOMRef.actions.close();
        this.args.onSave?.(this.tempSelectedObjects);
        this.tempSelectedObjects = A([]);
        this.initObjects();
    }

    @action
    onSearchAction() {
        this.initObjects();
        this.args.onSearchAction(this.searchText);
    }

	@action
	onTriggerInsert() {
        this.args.triggerInsertCallback?.(...arguments);
	}

    @action
    isSelectedObject(object) {
        return this.tempSelectedObjects?.any(selected => selected.id == object.id) || this.selectedObjects?.any(selected => selected.id == object.id);
    }

    @action
    isDisabledObject(object) {
        return this.disabledObjects?.any(selected => selected.id == object.id);
    }
}