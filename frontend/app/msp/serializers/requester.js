import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import BaseRequesterSerializer from 'freshservice/serializers/requester';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

export default class MSPRequesterSerializer extends BaseRequesterSerializer {
	@service moment;

	constructor() {
		super(...arguments);
		this.attrs = {
			...this.attrs,
			workspace: {
				serialize: 'id',
				deserialize: 'records',
			},
			locationId: {
				serialize: 'id',
				deserialize: 'records',
			},
			department: {
				serialize: false,
				deserialize: 'records',
			}
		};
	}

	normalize(modelClass, resourceHash, prop) {
		// Modify the raw data (resourceHash) to match Ember Data's expectations
		resourceHash.phone = resourceHash.work_phone_number ?? resourceHash.phone;
		resourceHash.mobile = resourceHash.mobile_phone_number ?? resourceHash.mobile;
		resourceHash.description = resourceHash.background_information || resourceHash.description;
		resourceHash.tags = resourceHash.tags?.map((tag) => ({ value: tag }));
		if (resourceHash.reporting_manager?.user?.name) {
			let reportingManager = resourceHash.reporting_manager?.user;
			resourceHash.reporting_manager = { ...reportingManager, details: `${reportingManager?.name} <${reportingManager?.email}>` };
		}
		// In Msp, department_ids and department_names are arrays but will be associated with only one department
		// so we will convert them to an object with id and value
		if(resourceHash.department_ids?.length) {
			resourceHash.department_ids = {
				id: resourceHash.department_ids[0],
				value: resourceHash.department_names?.[0]
			};
		} else {
			resourceHash.can_see_all_tickets_from_associated_departments = false;
		}
		if (resourceHash.location_id) {
			resourceHash.location_id = { id: resourceHash.location_id, name: resourceHash.location_name };
		}
		// Call the parent class's normalize method
		return super.normalize(modelClass, resourceHash, prop);
	}

	serialize(snapshot) {
		let json = super.serialize(...arguments);

		if (snapshot.record.workspaceId) {
			json.belongs_to_workspace_ids = [snapshot.record.workspaceId];
		}

		if (!json.belongs_to_workspace_ids) {
			json.belongs_to_workspace_ids = snapshot.__attributes.belongsToWorkspaceIds;
		}

		// location id is always shows up in the payload
		// if location id is not present in the snapshot changedAttributes, then we need to delete it from the payload
		delete json.location_id;

		const isAddNewRequesterPopUpSave = snapshot.adapterOptions.isAddNewRequesterPopUpSave;
		if (isAddNewRequesterPopUpSave) {
			// if the api call is from tickets page and when creating a new requester from the popup
			// there is no need to serialize the payload further other than setting belongs_to_workspace_ids
			// we can return json here since it will be already serialized in the base serializer "serializers/requester.js"
			return json;
		}

		// removing from local since this need not be sent to payload
		delete json.analytics_opt_in;
		delete json.reporting_manager;

		(json.work_phone_number = json.phone) && delete json.phone;
		(json.mobile_phone_number = json.mobile) && delete json.mobile;

		if (snapshot._changedAttributes?.locationId) {
			json.location_id = snapshot.record.locationId?.id || null;
		}

		// eslint-disable-next-line no-prototype-builtins
		if (json.department_ids) {
			json.department_ids = json.department_ids?.id ? [json.department_ids.id] : null;
			// if department_ids are updated we need to send canSeeAllTicketsFromAssociatedDepartments as well since it is dependent on department_ids
			json.can_see_all_tickets_from_associated_departments = snapshot.record.canSeeAllTicketsFromAssociatedDepartments;
		}

		if (json.secondary_emails?.length) {
			json.secondary_emails = json.secondary_emails.filter((email) => email);
		}

		if (json.tags?.length) {
			json.tags = json.tags.map((tag) => tag.value);
		}


		
		const { avatarData: avatarDataAttr } = snapshot._changedAttributes;
		const { avatarData, avatarUrl } = snapshot.record;
		if (avatarDataAttr && avatarData?.content) {
			json.image_avatar_data = snapshot.record.avatarData.content;
		}
		delete json.avatar_data;
		
		if(avatarUrl && !avatarData?.content) {
			json.image_avatar_data = "";
			json.avatar_attributes = {
				_destroy: "1"
			};
		}

		let isEdit = !snapshot.record.isNew;
		if (isPresent(json.custom_fields)) {
			json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
				momentService: this.moment,
				moduleFieldName: 'requester-field',
				convertCheckboxToBoolean: true,
				removePrefix: true ,
				isEdit: isEdit
			});
		}

		return json;
	}
}
