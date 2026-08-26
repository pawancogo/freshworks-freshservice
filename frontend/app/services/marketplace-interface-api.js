import Service, { inject as service } from "@ember/service";
import { MarketplaceConstants } from "freshservice/constants/marketplace-util";
import { next } from '@ember/runloop';
import { htmlSafe } from '@ember/template';

export default class MarketplaceInterfaceApiService extends Service {
	@service marketplaceAdapter;
	@service flashMessages;
	@service intl;

	resizeConstants = MarketplaceConstants.INTERFACE_OPTS.resizeConstants;
	notificationConstants = MarketplaceConstants.INTERFACE_OPTS.modalConfig.notification;
	typeMap = { 'error': 'danger' };
	serviceRequest = 'newSR';

	_triggerAction(page, options, actionName) {
		let conversionHash = {};
		if (page == this.serviceRequest) {
			conversionHash = MarketplaceConstants.namingConversion[page][actionName] || MarketplaceConstants.namingConversion[page][MarketplaceConstants.namingConversion.aliases[actionName]];
		} else {
			conversionHash = MarketplaceConstants.namingConversion[actionName] || MarketplaceConstants.namingConversion[MarketplaceConstants.namingConversion.aliases[actionName]];
		}

		let overrides =  MarketplaceConstants.namingConversion.overrides[page]?.[actionName] || MarketplaceConstants.namingConversion.overrides[page]?.[MarketplaceConstants.namingConversion.aliases[actionName]] || {};
		conversionHash = {
			...conversionHash,
			...overrides
		}
		let field = (conversionHash && conversionHash[options.id]) || options.id;
		let subField = (conversionHash && conversionHash[options.field]) || options.field;
		let apiOptions = {
			field: field,
			subField: subField,
			fieldValue: options.value || options.text || null,
			position: options.position,
			replace: options.replace,
			retainCursorPosition: options.retainCursorPosition
		}
		this.marketplaceAdapter.triggerAction(page, actionName, apiOptions);

		return Promise.resolve({ message: this.intl.t("fs.marketplace.ok") });
	}

	hideElement(args, page) {
		this.checkCustomField(page, args.options);
		return this._triggerAction(page, args.options, 'hide');
	}

	showElement(args, page) {
		this.checkCustomField(page, args.options);
		return this._triggerAction(page, args.options, 'show');
	}

	disableElement(args, page) {
		this.checkCustomField(page, args.options);
		return this._triggerAction(page, args.options, 'disable');
	}

	enableElement(args, page) {
		this.checkCustomField(page, args.options);
		return this._triggerAction(page, args.options, 'enable');
	}

	setValue(args, page) {
		this.checkCustomField(page, args.options);
		return this._triggerAction(page, args.options, 'setValue');
	}

	setOptions(args, page) {
		if (!MarketplaceConstants.interfaceNameMap[page].setOptionsFields.includes(args.options.id)) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.invalidAttr")
			});
		}
		if (!Array.isArray(args.options.value)) {
			return Promise.reject({
				error: this.intl.t("fs.tickets.errors.invalid_input")
			});
		}
		args.options.value=args.options.value.map(String);
		return this._triggerAction(page, args.options, 'setOptions');
	}

	click(args, page) {
		return this._triggerAction(page, args.options, 'click');
	}

	start(args, page) {
		return this._triggerAction(page, args.options, 'start');
	}

	toggle(args, page) {
		return this._triggerAction(page, args.options, 'toggle');
	}

	defaultApps(args, page) {
		return this._triggerAction(page, args.options, 'defaultApps');
	}

	showNotify(args) {
		let { title, message, type } = args.options;
		if (!message) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.noMessage")
			});
		}
		if (!type) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.noType")
			});
		}
		type = this.typeMap[type] ? this.typeMap[type] : type;
		if (typeof message === 'string') {
			message = message.substring(0, this.notificationConstants.messageLength);
		}
		if (!this.notificationConstants.types.includes(type)) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.unsupportedType")
			});
		}
		title = title && title.substring(0, this.notificationConstants.titleLength);
		let msg = htmlSafe(title ? `${title} ${message}` : message);
		this.flashMessages[type](msg);

		return Promise.resolve({ success: this.intl.t("fs.marketplace.success") });
	}

	showModal(args) {
		return new Promise((resolve) => {
			const options = args.options || {};
			const title = options.skipTitle
				? ''
				: (options.title || this.intl.t('fs.marketplace.default_modal_title'));

			this.marketplaceAdapter.showModal = true;
			this.marketplaceAdapter.modalData = {
				title,
				skipTitle: options.skipTitle,
				fullHeight: options.fullHeight,
				width: options.width,
				element: args.instance.element
			};

			next(() => {
				resolve({ message: this.intl.t("fs.marketplace.ok") });
			});
		});
	}

	showConfirm(args) {
		return new Promise((resolve, reject) => {
			let { title, message, saveLabel, cancelLabel } = args.options;

			this.marketplaceAdapter.showModal = true;
			// Added default value for title,saveLabel,cancelLabel as per document
			this.marketplaceAdapter.modalData = {
				title: title || this.intl.t('fs.marketplace.default_confirm_title'),
				message,
				saveLabel: saveLabel || this.intl.t('fs.common.save'),
				cancelLabel: cancelLabel || this.intl.t('fs.common.cancel'),
				resolve: (message) => {
					resolve(message);
				},
				reject: (message) => {
					reject(message);
				}
			};
		});
	}

	closeInstance(args, page) {
		this.marketplaceAdapter.showModal = false;
		this.marketplaceAdapter.publishEvent({type: MarketplaceConstants.eventMap[page]['mkpModalClose'], data: {}});
	}

	checkCustomField(page, options) {
		// Refer field_name function in components/ticket/lib/ticket/ticket_field/controller_methods.rb for regEx reference
		// Refer field_display_name in lib/api_form_field_methods.rb for how account id and trailing underscore is removed in backend


		// Remove all special characters
		// Replace &,<,>,space with amp,lt,gt,_ respectively
		// After the above conversion, if name starts with underscore or number, prepend it with 'cf_'
		// Squeeze multiple underscores into single underscore, remove the trailing underscore alone if present

		if (!MarketplaceConstants.interfaceNameMap[page].fields.includes(options.id)) {
			var field_name = options.id.toLowerCase().replace(/&/g, "amp").replace(/</g, "lt").replace(/>/g, "gt").replace(/[^\w\s]/g, "").trim().replace(/\s/g, "_").replace(/_+/g, "_");
			if (/^[\d_]/.test(field_name)) {
				field_name = 'cf_' + field_name;
			}
			field_name = field_name.replace(/_+/g, "_").replace(/_+$/, "");
			options.id = page == this.serviceRequest ? `sr_${field_name}` : `customFields.${field_name}`;
		}
	}

	resize(args) {
		let height = args.options.height;
		let instanceId = args.options.instanceId;
		if (!instanceId) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.appUnavailable")
			});
		}
		let type = this.resizeConstants.PIXEL;
		let typeString;

		if (typeof height === 'string') {
			height = height.toLowerCase().trim();
			let regex = this.resizeConstants.HEIGHT_REGEX;
			let match = regex.exec(height);
			if (match) {
				[, height, typeString] = match;
				type = (typeString === 'vh' || typeString === '%')
					? this.resizeConstants.PERCENTAGE
					: this.resizeConstants.PIXEL;
			}
		}

		if (isNaN(height)) {
			return Promise.reject({
				error: this.intl.t("fs.marketplace.errors.invalidHeight")
			});
		}
		let maxHeight = (type === this.resizeConstants.PERCENTAGE
			? this.resizeConstants.MAX_HEIGHT_PERCENT
			: this.resizeConstants.MAX_HEIGHT);

		height = height > maxHeight ? maxHeight : height;
		let iframe = document.getElementById(instanceId);
		if (type === this.resizeConstants.PERCENTAGE) {
			iframe.parentElement.style.height = `${height}vh`;
		} else if (type === this.resizeConstants.PIXEL) {
			iframe.parentElement.style.height = `${height}px`;
		}

		return Promise.resolve({
			message: this.intl.t("fs.marketplace.success")
		});
	}

	/*
	The following methods(hideAssociateAssetOption,hideAddNewRequesterBtns) are written for 5gn(there could be more clients using. need to verify).
	These methods will/should not be published in documentation.
	Going forward, use "hideElement" method with id="associateAsset/addRequester", since we have built hide/show apis for these during ember migration.
	Once all customers are fully migrated to ember we will ask existing customers to migrate to hideElement method, and will deprecate these methods.
	*/
	hideAssociateAssetOption(args, page) {
		args = Object.assign(args, {method: 'hideElement', options: {id: 'associateAsset'}});
		this.hideElement(args, page);
	}

	hideAddNewRequesterBtns(args, page) {
		args = Object.assign(args, {method: 'hideElement', options: {id: 'addRequester'}});
		this.hideElement(args, page);
	}
}
