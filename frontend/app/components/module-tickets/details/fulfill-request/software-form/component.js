import Component from '@glimmer/component';
import EmberObject from '@ember/object';

import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';
import { getOwner } from '@ember/application';

import translatePaths from 'freshservice/utils/translate-path-value';

import { ASSET_STAGE, TOASTR_TIMEOUT } from 'freshservice/constants/common/details/tabs/assets';
import { SOFTWARE_SEARCH_URL, LICENSE_FETCH_URL } from 'freshservice/constants/service-requests/common';
import { D42_SOFTWARE_SEARCH_URL, D42_FULFILL_SOFTWARE_URL } from 'freshservice/constants/d42';

export default class SoftwareAssetEditComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service store;
	@service currentUser;
	@service currentAccount;
	
	@tracked selectedAssetStage = null;
	@tracked selectedAssetLicense = null;
	@tracked assetDetails = null;
	@tracked licenses = [];
	@tracked disableLicenseField = true;

	hostURL = this.fetch.host;
	assetStage = ASSET_STAGE;

	get softwareFieldAttrs() {
		if (this.currentAccount.isD42Enabled) {
			const url = this.intl.formatMessage(D42_SOFTWARE_SEARCH_URL, {host: this.hostURL});
			return {
				url,
				optionLabelPath: 'text',
				optionTargetPath: 'results',
				fieldOptions: { searchUrlParam: 'term', ignoreSearchUrlPath: true }
			};
		} else {
			const url = this.intl.formatMessage(SOFTWARE_SEARCH_URL, {host: this.hostURL});
			return {
				url,
				optionLabelPath: 'name',
				optionTargetPath: 'applications',
				fieldOptions: { searchUrlParam: 'search_term', ignoreSearchUrlPath: true }
			};
		}
	}

	constructor() {
		super(...arguments);
		this.initData();
		translatePaths(ASSET_STAGE, this.intl);
	}


	get hasContractFeature() {
		return this.currentAccount.hasFeature('contract');
	}

	get viewContractPermission() {
		return this.hasContractFeature && this.currentUser.hasAbility('view_contracts') && !this.currentAccount.isD42Enabled;
	}

	@action
	initData() {
		this.assetDetails = EmberObject.extend(this.args.assetDetails)
			.reopen(buildValidations({ software: validator('presence', true) }))
			.create(getOwner(this).ownerInjection());
		this.selectedAssetStage = ASSET_STAGE.filter(stage => { return stage.id == this.assetDetails.stage })[0];

		if (this.assetDetails.software && this.viewContractPermission) {
			this.disableLicenseField = false;
			this.fetchLicenses(this.assetDetails.software.id);
		}
	}

	async fetchLicenses(id) {
		let licenseFetchUrl = this.intl.formatMessage(LICENSE_FETCH_URL, {id: id});
		await this.fetch.request(licenseFetchUrl)
			.then((result) => {
				this.licenses = result.licenses.map((license) => {
					license.id = license.id.toString();
					return license;
				})
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
			})
	}

	@action
	formFieldChange(model, propertyName, value) {
		if (propertyName === 'software' && this.viewContractPermission) {
			this.disableLicenseField = value ? false : true;
			value && this.fetchLicenses(value.id);
			if (!value && model.license) { // Initialize Model license data
				set(model, 'license', null);
			}
		}
		set(model, propertyName, value);
	}

	@(task(function* (asset) {
		let { validations } = yield asset.validate();

		if (validations.isValid) {
			let updateDataHash = {
				requested_item: {
					stage: Number(asset.stage)
				},
				requested_item_id: this.args.requestedItemId
			};

			// Build payload based on Device42 or legacy format
			if (this.currentAccount.isD42Enabled) {
				// Device42 format: use software_id, no license_id
				updateDataHash.software_id = asset.software.id;
			} else {
				// Legacy format: use application_id and license_id
				updateDataHash.application_id = asset.software.id;
				updateDataHash.license_id = asset.license ? asset.license : '';
			}

			// Conditionally use Device42 or legacy API
			const apiEndpoint = this.currentAccount.isD42Enabled ? D42_FULFILL_SOFTWARE_URL : 'fulfill_service_request';

			yield this.fetch.request(apiEndpoint, {
				method: 'POST',
				body: updateDataHash
			})
				.then((res) => {
					if(res.success) {
						this.args.updateAssociatedAsset?.(res.associated_assets);
						this.args.closeAssetEditModal();
						this.flashMessages.success(this.intl.t(`fs.tickets.assets.${this.currentAccount.isD42Enabled ? 'd42_software_updated_successfully' : 'asset_updated_successfully'}`), { timeout: TOASTR_TIMEOUT });
					} else {
						let errorKey;
						let errorMessage;
						if (this.currentAccount.isD42Enabled) {
							errorKey = 'fs.service_request.fulfill_error_msgs.fulfilled_sw_error_msg_to_d42';
							const softwareName = asset.software.text || asset.software.name;
							errorMessage = this.intl.t(errorKey, { softwareName });
						} else {
							if(res.user_exist){
								const hasLicense = updateDataHash.license_id;
								errorKey = `fs.service_request.fulfill_error_msgs.user_exists${hasLicense ? '_with_license' : ''}`;
								errorMessage = this.intl.t(errorKey);
							} else {
								errorKey = 'fs.service_request.fulfill_error_msgs.fulfilled_sw_error_msg';
								errorMessage = this.intl.t(errorKey);
							}
						}
						this.flashMessages.danger(errorMessage);
					}
				})
				.catch((error) => {
					const { errors } = error || {};

					if (errors?.[0]?.field === 'item_type' && errors?.[0]?.code === 'invalid_value') {
						this.flashMessages.danger(this.intl.t('fs.service_request.fulfill_item_error'), { timeout: TOASTR_TIMEOUT });
					} else if (error && error.code === 'access_denied') {
						this.flashMessages.danger(this.intl.t('fs.tickets.assets.fulfilled_asset_update_access_denied'), { timeout: TOASTR_TIMEOUT });
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
					}
				});
		}

	}).drop()) updateAsset;
}