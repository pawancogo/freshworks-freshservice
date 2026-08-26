import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class SurveyTriggerSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		survey: {
			deserialize: 'records'
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		json.trigger_type = snapshot.attributes().triggerType;
		let surveyRecord = snapshot.belongsTo('survey');

		// BE only need survey name & state to show it list view, hence instead of sending the entire survey store record, we only sent the name and state attributes.
		if (surveyRecord) {
			json.survey = {
				name: surveyRecord._attributes.name,
				state: surveyRecord._attributes.state,
				api_name: surveyRecord._attributes.apiName,
				workspace_id: surveyRecord._attributes.workspaceId
			}
		}
		return json;
	}

}
