import ApplicationSerializer from 'freshservice/serializers/application';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

export default class DepartmentSerializer extends ApplicationSerializer {
  @service currentAccount;
  @service moment;

  normalize(modelClass, resourceHash, prop) {
    // Modify the raw data (resourceHash) to match Ember Data's expectations
    resourceHash.domain_names = resourceHash.domains;
    // Call the parent class's normalize method
    return super.normalize(modelClass, resourceHash, prop);
  }

  serialize(snapshot) {
    let json = super.serialize(snapshot);

    if (snapshot.adapterOptions?.clientId) {
      json.workspace_id = snapshot.adapterOptions.clientId;
    }
	let isEdit = !snapshot.record.isNew;

	if (isPresent(json.custom_fields)) {
		json.custom_fields = serializeCustomFields(this.store, json.custom_fields, {
			momentService: this.moment,
			moduleFieldName: 'department-form-field',
			convertCheckboxToBoolean: true,
			removePrefix: true ,
			isEdit: isEdit
		});
	}
    
    return json;
  }
}
