import ApplicationSerializer from './application';

export default class IssueSerializer extends ApplicationSerializer {

	pushPayload(store, payload) {
		if (payload.statuses) {
			payload['project_task_statuses'] = payload.statuses;
			delete payload.statuses;
		}

		if (payload.priorities) {
			payload['project_task_priorities'] = payload.priorities;
			delete payload.priorities;
		}
		
		return super.pushPayload(store, payload);
	}

	normalizeResponse(store, modelClass, payload, id, requestType) {
		if ('body' in payload) {
			payload = payload.body;
			delete payload.body;
		}
		payload.issue.statuses = payload.statuses;

		if (payload.forms) {
			payload['project-task-form'] = payload.forms.map((form) => {
				if (form.fields) {
					form['form_id'] = payload.issue.form_id;
					payload['project-task-fields'] = form.fields;
					delete form.fields
				}
				return form;
			})
			delete payload.forms;
		}
		return super.normalizeResponse(store, modelClass, payload, id, requestType);
	}

	serialize(snapshot) {
		let json = super.serialize(snapshot);
		let record = snapshot.record;
		json.project_key = record.project.get('key');
		json.issue_id = snapshot.id;
		if ('skip_resource_calendar_sync' in json) {
			json.owner_id = record.ownerId;
		}
		return json;
	}
}
