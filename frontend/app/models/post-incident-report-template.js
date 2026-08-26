import Model, { attr, belongsTo } from '@ember-data/model';
import { memberAction, collectionAction } from 'ember-api-actions';
import Copyable from 'ember-data-copyable';
import { inject as service } from '@ember/service';
import { validator, buildValidations } from 'ember-cp-validations';
import { generateCopyTitle } from 'freshservice/utils/common';

const PRIMARY_STATUS = {
	ENABLED: 1,
	DISABLED: 0,
};

const Validations = buildValidations({
  title: {
    validators: [
      validator('presence', true),
      validator('length', { min: 1, max: 255 })
    ]
  }
});

export default class PostIncidentReportTemplateModel extends Model.extend(
	Copyable,
	Validations
) {
	@service() intl;

	@attr('string') title;
	@attr('string') contentHtml;
	@attr('number') state;
	@attr('number') primary;
	@attr('number') workspaceId;
	@attr('boolean') isRelatedIncidentEnabled;

	@attr('number', { readOnly: true }) createdById;
	@attr('number', { readOnly: true }) updatedById;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

	@belongsTo('agent') createdBy;
	@belongsTo('agent') updatedBy;
	@belongsTo('workspace') workspace;

	get copyableOptions() {
		return {
			overwrite: {
				title: generateCopyTitle(this.title, this.intl.t('fs.common.copy')),
				state: 0, // Set the state to 0 for the cloned template
			},
			ignoreAttributes: [
				'primary',
				'isRelatedIncidentEnabled',
				'workspaceId',
				'createdAt',
				'updatedAt',
				'createdBy',
				'updatedBy',
			],
		};
	}

	export = memberAction({
		path: 'export',
		type: 'POST',
	});

	markAsPrimary = collectionAction({
		path: 'mark-as-primary',
		type: 'PUT',

		after() {
			let updatedRecords = [
				{
					id: this.id,
					primary: PRIMARY_STATUS.ENABLED,
				},
			];
			this.store.peekAll('post-incident-report-template').forEach((record) => {
				if (
					record.id !== this.id &&
					record.primary === PRIMARY_STATUS.ENABLED
				) {
					updatedRecords.push({
						id: record.id,
						primary: PRIMARY_STATUS.DISABLED,
					});
				}
			});
			if (updatedRecords.length > 0) {
				this.store.pushPayload({
					'post-incident-report-templates': updatedRecords,
				});
			}
		},
	});

	uploadCustomTemplate = collectionAction({
		path: '',
		type: 'POST',
		before(attributes) {
			attributes.title = this.title;
			return attributes;
		},
	});

	saveTitle = memberAction({
		path: '',
		type: 'PUT',
		after(response) {
			this.store.pushPayload({
				'post-incident-report-template': response.post_incident_report_template,
			});
		},
	});

	/**
	 * This memberAction is used to get the converted content html
	 * once rts gives the response with the output path.
	 */
	fetchTransformedContent = collectionAction({
		path: 'fetch-transformed-content',
		type: 'GET'
	});
}
