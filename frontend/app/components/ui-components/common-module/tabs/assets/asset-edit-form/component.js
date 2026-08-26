import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { set, computed, action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import {
	ASSET_STAGE,
	SEARCH_URLS,
	TOASTR_TIMEOUT
} from 'freshservice/constants/common/details/tabs/assets';
import { D42_FULFILL_DEVICE_URL, HARDCODED_ASSET_STATES } from 'freshservice/constants/d42';

import translatePaths from 'freshservice/utils/translate-path-value';

const DEF_TIME_FORMAT = "h:mm A";
const TIME_INTERVAL = "00:15";
const INITIAL_TIME = "00:00";

export default class EntityDetailsAssetEditComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service store;
	@service dateTimeFormats;
	@service moment;

	@tracked selectedAssetState = null;
	@tracked selectedAssetStage = null;
	@tracked selectedDeptName = null;
	@tracked assetDetails = null;
	@tracked assetStateOptions = [];

	hostURL = this.fetch.host;
	assetStage = ASSET_STAGE;
	isReqItemConsumable = this.args.isReqItemConsumable;

	constructor() {
		super(...arguments);
		this.initData();
		translatePaths(ASSET_STAGE, this.intl);
	}

	get isD42Enabled() {
		return this.currentAccount.isD42Enabled;
	}

	get departmentFieldOption() {
		return { lookup_prefetch_url: this.intl.formatMessage(SEARCH_URLS["DEPARTMNET_LOOKUP_URL"], {q: this.assetDetails.departmentName}) };
	}

	get requesterFieldOption() {
		let deptId = this.assetDetails.departmentId ? this.assetDetails.departmentId : "";
		return {
			lookup_prefetch_url: this.intl.formatMessage(SEARCH_URLS["REQUESTER_LOOKUP_URL"], {q: this.assetDetails.userName, deptId: deptId}),
			optionsComponent: 'form-fields/user-field/select-options'
		};
	}

	get accountDateFormat() {
		return this.currentAccount.accountDateFormat;
	}

	get dateFieldOption() {
		return {
			dateFormat: this.accountDateFormat,
			allowClear: false,
			firstOption: INITIAL_TIME,
			lastOption: INITIAL_TIME,
			step: TIME_INTERVAL,
			twentyFourHrFormat: this.currentUser.timeFormat === '24h'
		}
	}

	@computed('assetDetails.departmentId')
	get requesterSearchURL() {
		let deptId = this.assetDetails.departmentId ? this.assetDetails.departmentId : "";
		return this.intl.formatMessage(SEARCH_URLS["REQUESTER_SEARCH_URL"], {deptId: deptId});
	}

	async initData() {
		this.assetDetails = this.args.assetDetails;
		this.selectedAssetStage = ASSET_STAGE.filter(stage => { return stage.id == this.assetDetails.stage })[0];

		if (!this.isReqItemConsumable) {
			await this.fetchAssetState.perform();

			this.selectedAssetState = this.assetStateOptions.filter(state => { return state.id == this.assetDetails.assetState })[0];

			this.selectedDeptName = this.assetDetails.departmentName;
		}
	}

	@(task(function* () {
		let fetchedAssetStates;

		if (this.isD42Enabled) {
			fetchedAssetStates = HARDCODED_ASSET_STATES;
		} else {
			fetchedAssetStates = yield this.fetch.request('assets/states')
				.catch((error) => {
					if (error && error.code === 'access_denied') {
						this.flashMessages.danger(this.intl.t('fs.tickets.assets.fulfilled_asset_update_access_denied'), { timeout: TOASTR_TIMEOUT });
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
					}
				});
		}

		if (fetchedAssetStates?.states) {
			this.assetStateOptions = fetchedAssetStates.states.map(asset => {
				asset.id = asset.id.toString();
				if (asset.default || asset.need_translation) {
					let assetName = asset.name.toLowerCase().split(' ').join('_');
					asset.name = this.intl.t(`fs.service_request.asset_states.${assetName}`);
				}
				return asset;
			});
		} else {
			this.assetStateOptions = [];
		}
	}).drop()) fetchAssetState;

	@(task(function* (asset) {
		let updateDataHash = {
			requested_item: {
				stage: Number(asset.stage)
			},
			requested_item_id: this.args.requestedItemId
		};

		if (!this.isD42Enabled) {
			updateDataHash.asset_ids = asset.displayId;
			if (!this.isReqItemConsumable) {
				let translatedAssignedOn = asset.assignedOn && this.moment.moment(asset.assignedOn).locale('en');
				updateDataHash.asset = {
					asset_state: asset.assetState,
					assigned_on_date: translatedAssignedOn.format(this.accountDateFormat),
					assigned_on_time: translatedAssignedOn.format(DEF_TIME_FORMAT),
					department_id: asset.departmentId,
					user_id: asset.userId
				}
			} else {
				updateDataHash.quantity = this.args.assetQtyDetails;
			}
			
		} else {
			// Device42 format: device_ids, device.state (no assigned_on)
			updateDataHash.device_ids = asset.displayId;
			
			if (!this.isReqItemConsumable) {
				updateDataHash.device = {
					state: Number(asset.assetState),
					department_id: asset.departmentId,
					user_id: asset.userId
				};
			}
		}

		if (this.isReqItemConsumable) {
			updateDataHash.quantity = this.args.assetQtyDetails;
		}

		const apiEndpoint = this.isD42Enabled ? D42_FULFILL_DEVICE_URL : 'fulfill_service_request';

		yield this.fetch.request(apiEndpoint, {
			method: 'POST',
			body: updateDataHash
		})
			.then((res) => {
				this.args.updateAssociatedAsset?.(res.associated_assets);
				this.args.closeAssetEditModal();
				// TODO: ITAM : Checking error scenario under .then as Device42 API currently returns 200 response in error scenario as well, should move under catch block
				if (this.isD42Enabled && !res.success) {
					this.flashMessages.danger(this.intl.t('fs.service_request.fulfill_error_msgs.fulfilled_device_error_msg'), { timeout: TOASTR_TIMEOUT });
				} else {
					this.flashMessages.success(this.intl.t(`fs.tickets.assets.${this.isD42Enabled ? 'd42_asset_updated_successfully' : 'asset_updated_successfully' }`), { timeout: TOASTR_TIMEOUT });
				}
				if (!this.isReqItemConsumable) {
					this.assetDetails.departmentName = this.selectedDeptName;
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
	}).drop()) updateAsset;

	@action
	formFieldChange(model, propertyName, value, selctOption) {
		if (propertyName === "departmentId") {
			this.selectedDeptName = value ? selctOption.optionGroups.toArray()[0].value : value;
			set(model, 'userId', null);
		}
		set(model, propertyName, value);
	}
}
