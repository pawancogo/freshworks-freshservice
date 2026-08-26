import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { inject as service } from '@ember/service';
import ApplicationSerializer from './application';

export default class WorkspaceSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	@service currentAccount;
	@service store;

	attrs = {
		locations: {
			embedded: 'always',
		},
		supportPortals: {
			embedded: 'always'
		},
	};

	/**
	 * Serializes the given JSON payload into a specific format.
	 *
	 * @param {Object} json - The JSON object to be serialized.
	 * @returns {Object} The serialized payload.
	 */
	getSerializedPayload(json = {}, { shouldIncludeLocation = false, markAsPrimaryId = undefined} = {}) {
		if (markAsPrimaryId) { //for marking the location as primary we can just set
			let markAsPrimaryJSON = {
				workspace: {
					metadata: {
						location_id: markAsPrimaryId
					}
				},
			};
			return markAsPrimaryJSON;
		}

		const {
			name,
			description,
			state,
			portal_id,
			p_cemail: email,
			p_cfirst_name: first_name,
			p_clast_name: last_name,
			p_cphone: phone,
			custom_fields = {},
			workspace_logo,
			domain
		} = json;

		const primary_contact = {
			first_name,
			last_name,
			email,
			phone,
		};

		const metadata = {};
		if (Object.keys(primary_contact).length > 0) {
			metadata.primary_contact = primary_contact;
		}

		if (Object.keys(custom_fields).length > 0) {
			let domTypes = ['url', 'decimal']
			this.store.peekAll('workspaceFormField').forEach((field) => {
				if (domTypes.includes(field.domType)) {
					const fieldName = field.name.replace('cf_', '');
					if (json.custom_fields[fieldName] === '') {
						json.custom_fields[fieldName] = null;
					}
				}
			});
			metadata.custom_fields = custom_fields;
		}

		if(domain) {
			metadata.email_domains = domain.map(({ value }) => value);
		}

		if (portal_id !== undefined) {
			metadata.support_portal_id = portal_id;
		}

		const requestJson = {
			workspace: {
				name,
				description,
				state,
				workspace_logo
			},
		};

		if (Object.keys(metadata).length > 0) {
			requestJson.workspace.metadata = metadata;
		}

		if (shouldIncludeLocation) {
			const [location] = json.locations;
			requestJson.workspace.metadata.location = location;
		}

		return requestJson;
	}

	processPortalObject(portal) {
		return {
			id: portal.id,
			name: portal.name,
			main_portal: portal.main_portal,
			portal_url: portal.portal_url,
			workspaces_count: portal.workspaces_count,
			portal_logo: portal.portal_logo,
		}
	}

	/**
	 * Normalizes the payload based on the request to the format ember data model expects.
	 *
	 * @param {Object} payload - The original payload to be normalized.
	 * @param {string} [requestName=''] - The name of the request (e.g., 'findRecord', 'updateRecord').
	 * @returns {Object} The normalized payload.
	 */
	getNormalisedPayload(payload, requestName = '') {
		const actualPayload =
			requestName === 'findRecord' ? payload?.workspace : payload;
		const { metadata = {} } = actualPayload;
		const { 
			primary_contact = {}, 
			location = {},
			email_domains = [],
			custom_fields,
			support_portal_id
		} = metadata;
		const {
			first_name: p_c_first_name = null,
			last_name: p_c_last_name = null,
			email: p_c_email = null,
			phone: p_c_phone = null,
		} = primary_contact;
		const {
			contact_name = null,
			email = null,
			phone = null,
			name = null,
			address: { city, state, country, zipcode, line1 } = {},
		} = location;

		const newPayload = {
			workspace: {
				...actualPayload,
				domain: email_domains?.map((value) => ({ value })),
				p_cfirst_name: p_c_first_name,
				p_clast_name: p_c_last_name,
				p_cphone: p_c_phone,
				p_cemail: p_c_email,
				custom_fields,
				portal_id: support_portal_id,
			},
		};

		if (requestName !== 'updateRecord') {
			const locationId = actualPayload?.metadata?.location?.id;
			newPayload.workspace.locations = locationId ? [
				{
					...actualPayload?.metadata?.location,
					type: 'location',
					is_primary: true,
					name,
					contact_name,
					email,
					phone,
					country,
					state,
					city,
					zipcode,
					address: line1,
				},
			] : [];
		}

		return newPayload;
	}

	serialize(snapshot) {
		let json = super.serialize(...arguments);
		let requestJson = {
			workspace: {
				...json,
			},
		};

		if (this.currentAccount.msp) {
			requestJson = this.getSerializedPayload(json, snapshot.adapterOptions);
		} else {
			const KEYS_TO_REMOVE = [
				'domain',
				'locations',
				'p_cemail',
				'p_cfirst_name',
				'p_clast_name',
				'p_cphone',
				'portal',
				'portalId',
				'support_portals'
			];
			KEYS_TO_REMOVE.forEach((key) => delete requestJson?.workspace?.[key]);
		}

		if (snapshot.adapterOptions) {
			let adapterOptions = snapshot.adapterOptions;
			requestJson.meta = {
				publish_service_items: adapterOptions.publishServiceItems,
				publish_solution_articles: adapterOptions.publishSolutionArticle,
			};
		}
		return requestJson;
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if (
			this.currentAccount.msp &&
			(requestName === 'createRecord' ||
				requestName === 'findRecord' ||
				requestName === 'updateRecord')
		) {
			if (payload?.workspace?.metadata?.support_portal_id) {
				const portalPayload = this.processPortalObject(payload.workspace.metadata.support_portal);
				store.pushPayload('portal', { portal: portalPayload });
			}

			payload = this.getNormalisedPayload(payload, requestName);
		}

		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}

	normalizeQueryResponse(store, ModelClass, payload, id, requestName) {
		if (payload?.workspaces) {
			payload.workspaces = payload.workspaces.map((workspace) => {
				const normalizedWorkspace = this.getNormalisedPayload(
					workspace,
					requestName
				);
				return normalizedWorkspace.workspace;
			});
		}
		return super.normalizeQueryResponse(
			store,
			ModelClass,
			payload,
			id,
			requestName
		);
	}
}
