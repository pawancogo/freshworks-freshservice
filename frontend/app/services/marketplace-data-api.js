import Service, { inject as service } from '@ember/service';
import { capitalize, underscore } from '@ember/string';
import { isBlank } from '@ember/utils';
import { MarketplaceDataConst } from 'freshservice/constants/marketplace-data-util';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { APPROVAL_TRANS_PATH_BY_KEY } from 'freshservice/constants/common/approvals';
import { DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';
import { OBJECT_UTILS } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class DataSourcesService extends Service {
	@service currentAccount;
	@service store;
	@service fetch;
	@service moment;
	@service intl;

	dataApiMap = MarketplaceConstants.dataApiMap;

	getDomainName() {
		return this.currentAccount.accountData.marketplace?.global_data?.domain?.domainName;
	}

	getLoggedInUser() {
		return this.currentAccount.accountData.marketplace?.global_data?.logged_in;
	}

	getHostName() {
		return this.currentAccount.accountData.marketplace?.global_data?.domain?.hostName;
	}

	getRecord(attribute, id) {
		if (DEFAULT_PLANNING_FIELDS.includes(underscore(attribute))) {
			return this.getChangePlanningFieldRecord(attribute, id);
		}

		if (['requestedFor', 'contact'].includes(attribute)) attribute = 'requester';

		let record = this.store.peekRecord(attribute, id);
		return record;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	getContext(page, attribute, context) {
		let record = this.getRecord(page, context);
		let id;
		if (attribute == 'agent') {
			attribute = 'responder';
		}
		id = record[attribute + 'Id'];
		if (attribute == 'requestedFor' && !id) {
			id = record['requesterId'];
		}
		return id;
	}

	formUrl(page, context, url, attribute) {
		let requestUrl, id;
		if (['requesterAssets', 'agent'].includes(attribute)) {
			if (attribute === 'requesterAssets') {
				attribute = 'requester';
			}
			id = this.getContext(page, attribute, context);
			if (id) {
				requestUrl = `${url}${id}`;
			}
		} else {
			requestUrl = `${this.dataApiMap.pageUrlMap[page]}/${context}/${url}`;
		}
		return { requestUrl, id };
	}

	async getAssociatedData(url, attribute, keyMap, page, id) {
		return this.fetch.request(url)
			.then(data => {
				let result = {};
				let associationNameMap = this.dataApiMap.associationNameMap;
				// If the attribute is in the associationNameMap, return the first item from the array. Otherwise, return the entire array.
				if (Object.keys(associationNameMap).includes(attribute)) {
					data = data[associationNameMap[attribute]][0];
					result[attribute] = data ? this.formatData(data, keyMap, attribute) : {};
				} else {
					result[attribute] = this.formatData(data[Object.keys(data)[0]], keyMap, attribute);
				}
				return result;
			})
			.catch(error => { // eslint-disable-line
				// TODO: handing error based on different scenario yet to finalize
				/*
				 * 1. For now, to make legacy parity api response we are sending a json in this format {'recentChildTickets': []} or {'associatedChange': []} in case of error scenario.
				 * in general apis mentioned in constant arrayResponseBackendApis are expected as empty array output, and rest of the apis are expected as empty hash output. Below if
				 * else condition is mantained for this purpose
				 * 2. For agent api, in case ticket do not have agent attached, backend return 404 not found
				 * For recentChildTickets api, in case there are no child ticket attached backend returns 400 validation error.
				 * Ticket is considered as orphan, backend considers a invalid request for an orpan ticket when it tries to get child ticket
				 */
				if (error.code === 'access_denied' && attribute === 'agent') { // in case we get access denied for agent we fetch data from model and show the data available in model
					let record = this.getRecord(attribute, id);
					let keyMap = MarketplaceDataConst.keyMapping['agentModel'];
					let result = {};
					result[attribute] = this.formatData(record, keyMap, attribute);
					return result;
				}
				if (this.dataApiMap.pageApis[page]?.arrayResponseBackendApis?.includes(attribute)) {
					return { [attribute]: [] };
				} else {
					return { [attribute]: {} };
				}
			});
	}

	getData(attribute, page, context) {
		let keyMap = MarketplaceDataConst.keyMapping[attribute],
			result = {};
		let associatedContentUrl;
		let pageSpecificApis = this.dataApiMap.pageApis[page];
		if (!pageSpecificApis && this.dataApiMap.globalApis.indexOf(attribute) == -1) {
			return { error: this.intl.t('fs.marketplace.errors.invalidModule') };
		}
		if (pageSpecificApis) {
			associatedContentUrl = pageSpecificApis.backendApis[attribute];
		}
		if (this.dataApiMap.globalApis.indexOf(attribute) != -1) {
			let data = this[`get${capitalize(attribute)}`]();
			result[attribute] = this.formatData(data, keyMap, attribute);
		} else if (pageSpecificApis.modelApis.indexOf(attribute) != -1) {
			const isChangePlanningField = DEFAULT_PLANNING_FIELDS.includes(underscore(attribute));

			// In case of change planning field we need change id to get the planning field
			if (attribute !== page && !isChangePlanningField) context = this.getContext(page, attribute, context);

			if (context) {
				let record = this.getRecord(attribute, context);
				if (record) {
					result[attribute] = this.formatData(record, keyMap, attribute);

					// If keyMap is empty result[attribute] can point to null, string or any type
					if(OBJECT_UTILS.isObject(result[attribute])) result[attribute].id = parseInt(result[attribute].id);
				} else {
					result[attribute] = {};
				}
			} else {
				result[attribute] = {};
			}
		} else if (associatedContentUrl) {
			let { requestUrl, id } = this.formUrl(page, context, associatedContentUrl, attribute);
			if (requestUrl) {
				result = this.getAssociatedData(requestUrl, attribute, keyMap, page, id);
			} else {
				result = { error: this.intl.t('fs.common.not_set') };
			}
		} else {
			result = { error: this.intl.t('fs.marketplace.errors.invalidAttr') };
		}
		return result;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	formatData(data, keyMap, attribute) {
		if (isBlank(keyMap) || isBlank(data)) {
			return data;
		}
		if (Array.isArray(keyMap)) {// this is the case when the expectation is an array, so we are passing same keymap for each item in the data array
			let result = [];
			data.forEach(d => {
				result.push(this.formatData(d, keyMap[0]));
			});
			return result;
		}
		let accountId = this.currentAccount.accountData.id;
		let arrayFields = this.dataApiMap.arrayFields;
		let result = {};
		Object.entries(keyMap).forEach(([key, value]) => {
			if (!Array.isArray(value) && typeof (value) === 'object') {
				result[key] = this.formatData(data, keyMap[key], attribute);
			} else {
				let dataValue = data;
				/* to understand this logic check the example of recentChildTickets mapping in marketplace-data-util file.
				 * this use case is when we have mapping of inner objects in a key like below
				 * {
				 *  a:{
				 *      b: 'data'
				 *    }
				 * }
				 * when we need to put 'data' into a key k1 the mapping is
				 * k1='a.b'
				 * that's why below logic has split by '.' and then loop to find out value 'data' and assign to key k1
				*/
				value.split('.').forEach(i => {
					dataValue = dataValue ? dataValue[i] : null;
					if (typeof dataValue == 'undefined') {
						dataValue = arrayFields.includes(i) ? [] : null; // in case the fields which are supposed to be array but the value is not present, the expected output should be []. for other empty fields should be null
					}
					if (this.dataApiMap.dateFields.includes(i)) { // added this logic to format date with local timezone
						dataValue = dataValue ? this.moment.moment(dataValue).format() : null;
					} else if (attribute && attribute === 'ticket') { // we are not getting direct values from ticket model for these 2 fields. so manipulating in this if else condition
						dataValue = this.ticketFieldConversion(i, dataValue, accountId);
					} else if (attribute && attribute === 'agent') {
						dataValue = this.agentFieldConversion(i, dataValue, data);
					} else if (attribute === "requester" || attribute === "requestedFor") {
						if (i === "departmentNames") {
							dataValue = dataValue ? dataValue.split(',') : [];
						}
					} else if (attribute === 'change') {
						dataValue = this.changeFieldConversion(i, dataValue, accountId);
					}
				});
				result[key] = dataValue;
			}
		});

		return result;
	}

	agentFieldConversion(i, dataValue, data) {
		if (i === 'agent_name') {
			dataValue = `${data?.first_name || ''} ${data?.last_name || ''}`;
		} else if (i === 'custom_fields' || i === 'customFields') {
			let customField = {};
			let cf = data.custom_fields || data.customFields || {};
			Object.entries(cf).forEach(([k, v]) => {
				customField[`cf_${k}`] = v; // for legacy parity we need to prepend cf_ in each of the custom fields for agent api
			});
			dataValue = customField;
		} else if ( i === 'id' || i === 'agentId'){
			dataValue = parseInt(dataValue);
		}
		return dataValue;
	}

	ticketFieldConversion(i, dataValue, accountId) {
		if (i === 'accountId') {
			dataValue = accountId;
		} else if (i === 'approvalStatus') {
			dataValue = dataValue ? parseInt(dataValue) : null;
		} else if (i === 'approvalStatusName') {
			dataValue = dataValue ? this.intl.t(APPROVAL_TRANS_PATH_BY_KEY[dataValue]) : null;
		} else if (i === "responderName") {
			dataValue = dataValue || this.intl.t('fs.common.no_agent');
		} else if (i === 'customFields') {
			dataValue = this.customFieldConversion(dataValue, accountId);
		}
		return dataValue;
	}

	changeFieldConversion(type, dataValue, accountId) {
		if (type === 'attachments') {
			dataValue = this.attachmentConversion(dataValue);
		} else if (type === 'customFields') {
			dataValue = this.customFieldConversion(dataValue, accountId);
		}

		return dataValue;
	}

	attachmentConversion(dataValue) {
		return dataValue ? dataValue.toArray().map(value => {
			let formattedValue = this.formatData(value, MarketplaceDataConst.keyMapping['attachment']);
			formattedValue.id = parseInt(formattedValue.id);
			return formattedValue;
		}) : undefined;
	}

	getChangePlanningFieldRecord(attribute, changeId) {
		attribute = underscore(attribute);
		if (DEFAULT_PLANNING_FIELDS.includes(attribute)) {
			let planningFields = this.store.peekAll('change-planning-field');
			return planningFields.find(pf => pf.changeId === changeId && pf.name === attribute)?.descriptionText;
		}
	}

	customFieldConversion(dataValue, accountId) {
		let customField = {};
			Object.entries(dataValue).forEach(([k, v]) => {
				let res;
				if (Array.isArray(v)) {
					res = [];
					v.forEach(i => i?.id ? res.push(i.id) : res.push(i)); // for legacy parity if the content is an array of objects, we only need array of ids
				} else if (typeof (v) === 'object') {
					res = v?.id || null; // for legacy parity, if the content is an object, we only need id of that object.
				} else {
					res = v;
				}
				customField[`${k}_${accountId}`] = res; // for each custom field in ticket api legacy parity we need to append _accountid
			});
			return customField;
	}
}
