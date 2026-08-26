/* eslint-disable no-inner-declarations */
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import dragDropLib from 'freshservice/utils/drag-sort-lib';
import makeElementResizable from 'freshservice/utils/make-element-resizable';
import { NATIVE_APP, WORKSPACE_DEFAULT_ESIGN_PROVIDER_ID, MKP_ROUTE_URLS } from 'freshservice/constants/admin/document-templates/esign-settings';
import { handleException } from 'freshservice/utils/roles-utils';
import { getStickyTopOffset } from 'freshservice/utils/common';

// Tolerance for edge detection to prevent false positives due to floating point precision
const EDGE_TOLERANCE = 1;

const E_SIGNATURE_PLACEHOLDER = `
	<div class='resizers'>
		<div class='resizer top-left'></div>
		<div class='resizer top-right'></div>
		<div class='resizer bottom-left'></div>
		<div class='resizer bottom-right'></div>
	</div>
	<div class="info">
		<img id="shell-img" src="/a/assets/images/document-templates/pen-move.svg">
		<span class="sign-label"></span>
	</div>
	<div class="esign-quick-actions">
		<div class="action-wrapper hide">
			<div id="delete-sign" class="ficon-trash-o"></div>
		</div>
	</div>
`;

export default class AdminDocumentTemplatesEsignComponent extends Component {
	wsUrlPrefix = null;
	signatureList = A([]);
	pageHeight; // Rendered canvas height (dynamic, changes with zoom/window size)
	pageWidth; // Rendered canvas width (dynamic, changes with zoom/window size)
	referencePdfHeight; // Actual PDF height in points (fixed for the document)
	referencePdfWidth; // Actual PDF width in points (fixed for the document)

	@service router
	@service infinity;
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service documentTemplates;

	@tracked signatureSchema;
	@tracked showSignatureInfoModal = false;
	@tracked showSignDeleteConfirmation = false;
	@tracked selectedSign;
	@tracked labelAlreadyExists;
	@tracked enableReorder = false;
	@tracked showPreview = false;
	@tracked isPreviewLoading = true;
	@tracked esignProviderOptions;
	@tracked selectedEsignProvider = {};
	@tracked isEsignDropdownLoading = true;

	marketplaceAppUrl = MKP_ROUTE_URLS.MANAGE_APPS;

	get uniqSignatureList() {
		let uniqSignatures = this.args.signatureList.mapBy('name').uniq();
		let uniqSigns = A([]);
		uniqSignatures.forEach(name => {
			uniqSigns.pushObject(this.args.signatureList.findBy('name', name));
		});
		return A(uniqSigns.sortBy('order'));
	}

	get isEsignTabSelected() {
		return this.args.currentTab?.name === 'esign';
	}

	get showEsignActionButtons() {
		return this.isEsignTabSelected;
	}

	get hideEsignSection() {
		return !this.isEsignTabSelected;
	}

	get isWorkspaceDefaultEsignProviderSelected() {
		return this.args.modelSchema.esignAppId == WORKSPACE_DEFAULT_ESIGN_PROVIDER_ID;
	}

	get isSelectedEsignProviderDisabled() {
		return this.selectedEsignProvider?.isDisabled;
	}

	get personalisedHeaderClass() {
		// If the sticky header offset is greater than 100, assume a personalized banner is shown and adjust layout accordingly.
		return getStickyTopOffset() > 100 ? 'include-header' : '';
	}

	constructor() {
		super(...arguments);
		this.signatureList = A(this.args.signatureList.map(sign => ({...sign})));
		if (this.args.isEdit && this.signatureList.length) {
			this.setupEsignProviderDropdown.perform();
		}
	}

	@task(function*() {
		try {
			const [esignAppsData, defaultEsignProvider] = yield Promise.all([
				this.store.findAll('esign-app'),
				this.documentTemplates.fetchDefaultEsignProvider.perform()
			]);

			const esignApps = esignAppsData.toArray();
			// if it was create page, set workspace default option as default option
			if (!this.args.isEdit) {
				this.args.modelSchema.set('esignAppId', WORKSPACE_DEFAULT_ESIGN_PROVIDER_ID);
			}
			this.esignProviderOptions = this.getEsignProviderOptions(esignApps, defaultEsignProvider);
			this.setSelectedEsignProvider();

			this.isEsignDropdownLoading = false;
		} catch (e) {
			this.handleError(e);
		}
	}).drop() setupEsignProviderDropdown;

	getEsignProviderOptions(esignApps, defaultEsignProvider) {
		let workspaceDefaultOption;

		if(defaultEsignProvider?.esign_app_id == NATIVE_APP.id) {
			workspaceDefaultOption = NATIVE_APP;
		} else {
			workspaceDefaultOption = esignApps.find(app => app.id == defaultEsignProvider?.esign_app_id)?.toJSON();
		}

		const defaultOption = {
			...workspaceDefaultOption,
			name: this.intl.t('fs.module_admin.document_templates.workspace_default', { app_name: workspaceDefaultOption.name }),
			appId: workspaceDefaultOption.id,
			id: '-1',
			isDisabled: !workspaceDefaultOption.esignEnabled || !workspaceDefaultOption.appEnabled,
			isDefault: true
		};

		return [
			defaultOption,
			{ ...NATIVE_APP },
			...esignApps
		];
	}


	handleError(e) {
		handleException({
			errors: e?.errors || [],
			fallbackLocaleKey: 'fs.errors.something_went_wrong',
			flashMessages: this.flashMessages,
			intl: this.intl
		});
	}

	@action
	onProviderChange() {
		this.setSelectedEsignProvider();
	}

	setSelectedEsignProvider() {
		this.selectedEsignProvider = this.esignProviderOptions.find(option => option.id == this.args.modelSchema.esignAppId) || {};
		this.args.setSelectedEsignProvider(this.selectedEsignProvider);
	}

	@action
	onEsignTabSelect() {
		if(this.isEsignTabSelected) {
			// Check if e-sign tab is selected, and preview not yet shown
			if(!this.showPreview) {
				this.showPreview = true;
			}
			// Load esign provider dropdown when e-sign tab was selected
			if(!this.setupEsignProviderDropdown.isRunning && !this.setupEsignProviderDropdown.lastSuccessful) {
				this.setupEsignProviderDropdown.perform();
			}
		}
	}

	// Called whenever the attachment is updated, to preview the latest attachment.
	@action
	reloadSignaturePreview() {
		this.isPreviewLoading = true;
	}

	@action
	afterPdfLoaded() {
		this.isPreviewLoading = false;
	}

	extractPdfDimensions() {
		const canvas = document.querySelector('#pdf-page-1 canvas');
		if (!canvas) return;

		const pdfWidth = parseFloat(canvas.dataset.pdfWidth);
		const pdfHeight = parseFloat(canvas.dataset.pdfHeight);

		if (pdfWidth && pdfHeight) {
			// Round to 2 decimal places to eliminate floating-point noise from PDF.js
			// This ensures consistency with standard PDF dimensions (e.g., A4: 841.89 x 595.28)
			this.referencePdfWidth = Math.round(pdfWidth * 100) / 100;
			this.referencePdfHeight = Math.round(pdfHeight * 100) / 100;
		}
	}

	@action
	updateSignatureList() {
		this.signatureList = A(this.args.signatureList.map(sign => ({...sign})));
	}

	@action
	initializeSignaturePlaceholder() {
		let signatureInfo = A(this.signatureList);
		this.setPageDimensions();
		this.extractPdfDimensions();
		

		signatureInfo.forEach(esign => {
			if (!document.querySelector(`#sign-${esign.id}`)) {
				let signatureNode = document.createElement('div');
				signatureNode.setAttribute('id', `sign-${esign.id}`);
				signatureNode.setAttribute('draggable', true);
				signatureNode.addEventListener('dragstart', (e) => { this.onDragstart(e) });
				signatureNode.addEventListener('dragend', (e) => { this.onDragend(e) });
				signatureNode.classList.add('signature-shell', 'resizable');
				signatureNode.innerHTML = E_SIGNATURE_PLACEHOLDER;
				signatureNode.querySelector('.info .sign-label').innerText = esign.name;
				signatureNode.style.left = `${(esign.x/this.referencePdfWidth) * 100}%`;
				signatureNode.style.top = `${(esign.y/this.referencePdfHeight) * 100}%`;
				signatureNode.style.height = `${(esign.height/this.referencePdfHeight) * 100}%`;
				signatureNode.style.width = `${(esign.width/this.referencePdfWidth) * 100}%`;
				document.querySelector(`#pdf-page-${esign.page}`)?.appendChild(signatureNode);
				makeElementResizable(`#sign-${esign.id}`, this.onStopResize);
				this.initSignatureActions(esign.id, this);
			}
		})
	}

	/**
	 * This method initialises the signature shell deletion actions and also attachs the delete action
	 */
	initSignatureActions(id) {
		const signElId = `sign-${id}`
		this.attachSignatureActions(signElId, id);
		let actionsWrapper = document.querySelector(`#${signElId} .esign-quick-actions`);
		actionsWrapper.addEventListener('mouseenter', () => {
			document.querySelector(`#${signElId} .action-wrapper`)?.classList?.remove('hide');
		});
		actionsWrapper.addEventListener('mouseleave', () => {
			document.querySelector(`#${signElId} .action-wrapper`)?.classList?.add('hide');
		});
	}

	/**
	 * This method attaches the delete sign action to the signature shell
	 */
	attachSignatureActions(signElementId, id) {
		document.querySelector(`#${signElementId} #delete-sign`)?.addEventListener('click', () => { this.deleteSignPlaceholder(id) })
	}

	setPageDimensions() {
		const pageContainer = document.querySelector('#pdf-page-1');
		if (pageContainer) {
			this.pageHeight = pageContainer.clientHeight;
			this.pageWidth = pageContainer.clientWidth;
		}
	}

	/**
	 * The signature shells and pages have ids such as `sign-<ID>`, `page-<ID>`, `pdf-page-<ID>` respectively. This
	 * helper method returns the signature or page id.
	 */
	getId(elementId) {
		return +elementId?.split('-').pop();
	}

	@action
	esignItemDragStart({ event, element }) {
		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.esign-info');
		}
	}

	@action
	esignItemDragEnd({ sourceList, sourceIndex, targetList, targetIndex }) {
	dragDropLib.updateReorderPositions({ sourceList, sourceIndex, targetList, targetIndex, reorderPosition: this.reorderPosition }, {});
		targetList.forEach((signObj, idx) => {
			// When reordering we need to ensure to update the order of the clone signs too
			let signList = this.signatureList.filterBy('name', signObj.name);
			if (signList.length) {
				signList.forEach(signEle => {
					set(signEle, 'order', idx);
				})
			} else {
				let esign = this.signatureList.findBy('name', signObj.name);
				set(esign, 'order', idx);
			}
		});

		this.args.updateSignatureList(this.signatureList);
	}

	/**
	 * This action enables the list reordering and saves the pre-saved sort order
	 */
	@action
	enableListReorder() {
		this.originalSortOrder = {};
		this.uniqSignatureList.forEach((signObj) => {
			this.originalSortOrder[signObj.id] = signObj.order;
		});
		this.enableReorder = true;
	}

	/**
	 * This action cancels the newly sorted order list to old ordering
	 */
	@action
	cancelSortOrder() {
		if (this.originalSortOrder) {
			this.signatureList.forEach((signObj) => {
				set(signObj, 'order', this.originalSortOrder[signObj.id]);
			});
			this.args.updateSignatureList(this.signatureList);
		}
		this.enableReorder = false;
	}

	@action
	saveSortOrder() {
		this.originalSortOrder = null;
		this.enableReorder = false;
	}

	/**
	 * This action is called on switching the tabs. To adhere to DDAU principle we update the signature list
	 * information in the form component
	 */
	@action
	onTabSelect(tab) {
		if (tab?.name !== 'esign') {
			this.args.updateSignatureList(this.signatureList);
			this.args.modelSchema.send('becomeDirty');
			this.args.tabSelect({ name: tab.name });
		}
	}

	@action
	addSignature(esignMeta = {}, isCopyOfSign = false) {
		this.signatureSchema = esignMeta;
		this.labelAlreadyExists = false;
		// If we are dragging and dropping the sign from the added signature list we clone it else we shown the new sign addition modal
		if (!isCopyOfSign) {
			this.showSignatureInfoModal = true;
		} else {
			this.saveSignature();
		}
	}

	@action
	update(model, property, value) {
		set(this.signatureSchema, property, value);
		this.labelAlreadyExists = !!this.uniqSignatureList.find(sign => sign.name?.toLowerCase() === value.toLowerCase());
	}

	@action
	saveSignature() {
		let signatureNode = document.querySelector(`#sign-${this.signatureSchema.id}`);
		signatureNode.querySelector('.info .sign-label').innerText = this.signatureSchema.name;
		
		this.signatureList.pushObject(this.signatureSchema);
		this.args.updateSignatureList(this.signatureList);
		this.showSignatureInfoModal = false;
	}

	@action
	cancelSignatureAdd() {
		this.showSignatureInfoModal = false;
		document.querySelector(`#sign-${this.signatureSchema.id}`)?.remove();
	}

	@action
	confirmSignatureDelete(signature, confirmDelete = false) {
		if (this.args.isEdit) {
			if (confirmDelete) {
				this.deleteSign(signature);
				this.showSignDeleteConfirmation = false;
				this.selectedSign = null;
			} else {
				this.showSignDeleteConfirmation = true;
				this.selectedSign = signature;
			}
		} else {
			this.deleteSign(signature);
		}
	}

	@action
	cancelDeleteConfirmation() {
		this.selectedSign = null;
	}

	/**
	 * Deletes the signature from the main list and all the shells added on the page
	 */
	@action
	deleteSign(signature) {
		let signsToDeleteList = this.signatureList.filter(sign => (sign.name === signature.name));
		let deletedItemOrder = signsToDeleteList[0].order;
		signsToDeleteList.forEach(sign => {
			document.querySelector(`#sign-${sign.id}`)?.remove();
			this.signatureList.removeObject(sign);
		});
		// Update the order for the remaining elements
		this.signatureList.forEach(sign => {
			if (sign.order > deletedItemOrder) {
				sign.order -= 1;
			}
		});
		this.args.updateSignatureList(this.signatureList);
		// After all signatures are deleted, to show manage button again when new signature was added, resetting flags here
		if(!this.signatureList.length) {
			this.saveSortOrder();
		}
	}

	/**
	 * Deletes individual signature shells from the page
	 */
	@action
	deleteSignPlaceholder(id) {
		let signature = this.signatureList.findBy('id', +id);
		this.signatureList.removeObject(signature);
		// If there are existing copies of the sign do nothing, else
		let isElementExisting = this.signatureList.findBy('id', +id);
		if (!isElementExisting) {
			// Update the order for the remaining elements
			this.signatureList.forEach(sign => {
				if (sign.order > signature.order) {
					sign.order -= 1;
				}
			});
		}
		this.args.updateSignatureList(this.signatureList);
		document.querySelector(`#sign-${id}`).remove();
	}

	getLeftAndTopInfo(left, top) {
		const relativeLeft = left / this.pageWidth;
		const relativeTop = top / this.pageHeight;
		
		const absoluteLeft = Math.round(relativeLeft * this.referencePdfWidth * 100) / 100;
		const absoluteTop = Math.round(relativeTop * this.referencePdfHeight * 100) / 100;

		return {
			relativeLeft,
			relativeTop,
			absoluteLeft,
			absoluteTop
		};
	}

	getHeightAndWidthInfo(height, width) {
		const relativeHeight = height / this.pageHeight;
		const relativeWidth = width / this.pageWidth;

		const absoluteHeight = relativeHeight * this.referencePdfHeight;
		const absoluteWidth = relativeWidth * this.referencePdfWidth;

		return {
			relativeHeight,
			relativeWidth,
			absoluteHeight,
			absoluteWidth
		};
	}

	/**
	 * This action method is the callback when the signature shell resizing is stopped
	 */
	@action
	onStopResize(element, { height, width }) {
		let id = this.getId(element.id);
		let signature = this.signatureList.findBy('id', +id);
		// We dont know if the page was resized
		this.setPageDimensions();

		const pageContainer = element.parentElement;
		const containerHeight = pageContainer?.clientHeight || this.pageHeight;
		let finalHeight = height;
		let finalTop = element.offsetTop;

		// Check if resize causes bottom overflow
		const elementBottom = element.offsetTop + height;
		if (elementBottom > (containerHeight + EDGE_TOLERANCE)) {
			// Clamp height to stay within bounds
			finalHeight = containerHeight - element.offsetTop;
			this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.invalid_drop_area'));
		}

		let { relativeLeft, relativeTop, absoluteLeft, absoluteTop } = this.getLeftAndTopInfo(element.offsetLeft, finalTop);
		element.style.left = `${relativeLeft * 100}%`;
		element.style.top = `${relativeTop  * 100}%`;
		signature.x = absoluteLeft;
		signature.y = absoluteTop;

		let { relativeHeight, relativeWidth, absoluteHeight, absoluteWidth } = this.getHeightAndWidthInfo(finalHeight, width);
		element.style.height = `${relativeHeight * 100}%`;
		element.style.width = `${relativeWidth  * 100}%`;
		signature.height = absoluteHeight;
		signature.width = absoluteWidth;
		this.args.updateSignatureList(this.signatureList);
	}

	@action
	onDragstart(event) {
		// Prevent this event when reordering is enabled but allow new signature shell to be added
		if (this.enableReorder && event.target.id !== 'signature-placeholder') {
			return false;
		}

		event.dataTransfer.clearData('text/plain');
		// Dragging creates a new node which is shown as being dragged, we hide the parent node from view so it doesnt appears as a duplicate copy
		setTimeout(function(){
			if (!event.target?.id.includes('signature-placeholder')) {
				event.target.style.visibility = "hidden";
				event.target.classList.add('dragging');
			}
		}, 0);
		let style = window.getComputedStyle(event.currentTarget, null);
		let left = style.getPropertyValue("left") !== 'auto' ? style.getPropertyValue("left") : 0;
		let top = style.getPropertyValue("top") !== 'auto' ? style.getPropertyValue("top") : 0;

		if (event.target.id) {
			left = event.offsetX;
			top = event.offsetY;
		}
		let dragData = { left, top };
		let cloneSignId = event.target.getAttribute('data-id');
		// If we are dragging the already added signature shell on the page
		let existingSignId = this.getId(event.target.id);
		let existingSignatureInfo = this.signatureList.findBy('id', +existingSignId) || {};

		if (existingSignatureInfo.id || cloneSignId) {
			dragData.signatureElId = cloneSignId || existingSignId;
		}
		if (existingSignatureInfo.page) {
			dragData.pageId = existingSignatureInfo.page;
		}
		event.dataTransfer.setData("text/plain", JSON.stringify(dragData));

		// Create the drag image only for the added list items
		if (!this.enableReorder && event.target.id !== 'signature-placeholder' && !event.target.classList.contains('signature-shell')) {
			dragDropLib.updateElementPosition(event, event.target, '.esign-info');
		}
	}

	@action
	onDragend(event) {
		event.target.style.visibility = "visible";
		event.target.classList.remove('dragging');
		let id = this.getId(event.target.id);
		let signature = this.signatureList.findBy('id', +id);
		if (signature) {
			this.setPageDimensions();
			const element = event.target;
			const pageContainer = element.parentElement;

			let { absoluteLeft, absoluteTop } = this.getLeftAndTopInfo(element.offsetLeft, element.offsetTop);
			signature.x = absoluteLeft;
			signature.y = absoluteTop;

			// Boundary validation for same-page moves - clamp if signature overflows bottom boundary
			if (pageContainer) {
				const containerHeight = pageContainer.clientHeight;
				const elementBottom = element.offsetTop + element.offsetHeight;

				if (elementBottom > (containerHeight + EDGE_TOLERANCE)) {
					const maxTop = containerHeight - element.offsetHeight;
					element.style.top = `${(maxTop / this.pageHeight) * 100}%`;
					signature.y = Math.round((maxTop / this.pageHeight) * this.referencePdfHeight * 100) / 100;
					this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.invalid_drop_area'));
				}
			}

			this.args.updateSignatureList(this.signatureList);
		}
	}

	@action
	onDragOver(event) {
		event.preventDefault();
		event.target.classList.add('active-drop');
	}

	@action
	onDragLeave(event) {
		event.preventDefault();
		event.target.classList.remove('active-drop');
	}

	@action
	onDrop(event) {
		let id = this.signatureList.length + 1; // Used to set the signature placeholder element id (first-time alone);
		let dragData = JSON.parse(event.dataTransfer.getData("text/plain") || "{}");
		if (!Object.keys(dragData).length) return;

		let signatureElId = dragData.signatureElId; // Signature placeholder element id
		let pageId = dragData.pageId; // Signature placeholder page container element id
		let isCopyOfSign = signatureElId && !pageId;
		let isMovedToAnotherPage = pageId && (pageId !== this.getId(event.currentTarget.id)); // If the placeholder is moved another page from its current page
		let signatureElementInfo = document.querySelector(`#sign-${signatureElId}`)?.getBoundingClientRect() || { width: 200, height: 42 };
		event.target.classList.remove('active-drop');

		const containerRect = event.currentTarget.getBoundingClientRect();
		const mouseX = event.clientX - containerRect.left;
		const mouseY = event.clientY - containerRect.top;
		
		let positionX = (mouseX - parseInt(dragData.left, 10));
		let positionY = (mouseY - parseInt(dragData.top, 10));
		let signatureNode;
		if (signatureElId && pageId) {
			signatureNode = document.querySelector(`#sign-${signatureElId}`);
		} else {
			signatureNode = document.createElement('div');
			signatureNode.setAttribute('id', `sign-${id}`);
			signatureNode.classList.add('signature-shell', 'resizable');
			signatureNode.innerHTML = E_SIGNATURE_PLACEHOLDER;
		}

		const containerWidth = event.currentTarget.clientWidth;
		const containerHeight = event.currentTarget.clientHeight;

		// Validate drop position is within container bounds
		if (positionX < 0 || (positionX + signatureElementInfo.width) > (containerWidth + EDGE_TOLERANCE)) {
			this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.invalid_drop_area'));
			return false;
		}
		if(positionY < 0 || (positionY + signatureElementInfo.height) > (containerHeight + EDGE_TOLERANCE)) {
			this.flashMessages.danger(this.intl.t('fs.module_admin.document_templates.invalid_drop_area'));
			return false;
		}

		this.setPageDimensions();
		let { relativeLeft, relativeTop, absoluteLeft, absoluteTop } = this.getLeftAndTopInfo(positionX, positionY);

		signatureNode.style.left = `${relativeLeft * 100}%`;
		signatureNode.style.top = `${relativeTop  * 100}%`;


		if (!pageId) {
			// When the signature is being added for the first time
			event.currentTarget.appendChild(signatureNode);
			let nodeInfo = signatureNode?.getBoundingClientRect();
			let { relativeHeight, relativeWidth, absoluteHeight, absoluteWidth } = this.getHeightAndWidthInfo(nodeInfo.height, nodeInfo.width);

			signatureNode.style.height = `${relativeHeight * 100}%`;
			signatureNode.style.width = `${relativeWidth  * 100}%`;
			signatureNode.setAttribute('draggable', true);
			signatureNode.addEventListener('dragstart', (e) => { this.onDragstart(e) });
			signatureNode.addEventListener('dragend', (e) => { this.onDragend(e) });
			let copiedSignInfo = isCopyOfSign ? this.signatureList.findBy('id', +signatureElId) : null;
			this.addSignature({
				name: copiedSignInfo?.name || '',
				id: id,
				x: absoluteLeft,
				y: absoluteTop,
				height: absoluteHeight,
				width: absoluteWidth,
				page: this.getId(event.currentTarget.id),
				order: copiedSignInfo ? copiedSignInfo.order : this.uniqSignatureList.length
			}, isCopyOfSign);
			makeElementResizable(`#sign-${id}`, this.onStopResize);
			this.initSignatureActions(id);
			return false;
		} else if (isMovedToAnotherPage) {
			event.preventDefault();
			// When you move the signature shell from one page to another
			event.currentTarget.appendChild(signatureNode);
			document.querySelector(`#pdf-page-${pageId} #sign-${signatureElId}`)?.remove();
			// update the page and coordinates for the sign moved to new page
			let signature = this.signatureList.findBy('id', +signatureElId);
			signature.page = this.getId(event.currentTarget.id);
			signature.x = absoluteLeft;
			signature.y = absoluteTop;
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
	}
}
