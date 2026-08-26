import Model, { attr, belongsTo, hasMany } from '@ember-data/model';
import { buildValidations, validator } from "ember-cp-validations";
import { memberAction } from 'ember-api-actions';
import { computed } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { fragment } from 'ember-data-model-fragments/attributes';
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';
import { EMAIL_REGEX } from 'freshservice/constants/app-constants';


const Validations = buildValidations({
    title: {
        validators: [
            validator('presence', true),
            validator('length', { min: 1, max: 255 })
        ]
    },
    bodyHtml: [
        validator('presence', true),
        validator('rich-text-validator', {
            messageKey: 'fs.validation.required',
            includeImageCheck: true
        })
    ],

    visibleFrom: [
        validator('presence', {
            presence: true,
            disabled: computed('model.{isNew,state}', function(){
                return !this.model.isNew && this.model.state==='active'
            })
        }),
        validator('iso-date', {
            onOrAfter: computed('model.currentDateTime', function(){
                return this.model.currentDateTime.toISOString();
            }),
            precision: 'date',
            ignoreWhen: function(value, options, model) {
                return !model.isNew && model.state==='active';
            }
        })
    ],

    visibleTill: validator('iso-date', {
        after: computed('model.{currentDateTime,visibleFrom}' , function(){
                return this.model.currentDateTime.isBefore(this.model.visibleFrom) ? this.model.visibleFrom : this.model.currentDateTime.toISOString();
        }),
        precision: 'time'
    }),

    visibility: validator('presence', true),

    agentGroupIds: validator('presence', {
        presence: true,
        disabled: computed('model.agents', function() {
            return this.model.agents !== 'groups';
        })
    }),
    agentGroupData: validator('presence', {
		presence: true,
		disabled: computed('model.agents', function() {
			return this.model.agents !== 'groups';
		})
	}),
	groupData: validator('presence', {
		presence: true,
		disabled: computed('model.requesters', function() {
			return this.model.requesters !== 'groups';
		})
	}),
    groupIds: validator('presence', {
        presence: true,
        disabled: computed('model.visibility', 'model.groupDepartmentIds.[]', 'model.requesters', function() {// eslint-disable-line
            let { visibility, groupDepartmentIds, requesters } = this.model;

            if(visibility == 'grouped_visibility' && groupDepartmentIds?.length == 0) {
                return false;
            }

            if (requesters === 'groups') {
                return false;
            }

            return true;
        })
    }),
    departmentIds:validator('presence', {
        presence: true,
        disabled: computed('model.visibility', 'model.groupDepartmentIds.[]', function() {// eslint-disable-line
            let { visibility, groupDepartmentIds } = this.model;

            if(visibility == 'grouped_visibility' && groupDepartmentIds && groupDepartmentIds.length == 0) {
                return false;
            }

            return true;
        })
    }),
    workspaceId:validator('presence', true),
		additionalEmails: [
			validator('presence', {
				messageKey: 'fs.dashboard.announcements.multi_step_form.channel.channel_validation_message',
				presence: true,
				disabled: computed(`model.additionalConfig.slack.enabled`, `model.additionalConfig.slack.channel_ids`, `model.visibility`, function() {
					//*This will not affect the existing announcement form as visibility "none" option is not available in existing announcement form, hence on the below condition always returns true.
					let isVisibleToNone = this.model.visibility===AUDIENCE_STRINGS.NONE;
					return !( isVisibleToNone && (!this.model.additionalConfig.slack?.enabled || !this.model.additionalConfig.slack?.channel_ids.length));
				})
			}),
			validator('custom-email', {
				type: 'email',
				regex: EMAIL_REGEX,
				multiple: true
			}),
			validator('presence', {
				messageKey: 'fs.dashboard.announcements.multi_step_form.channel.email_validation_message',
				presence: true,
				disabled: computed('model.{additionalConfig.email_all_audience,additionalEmails,additionalEmails.length,sendEmail,visibility}', function() {
					if (!this.model.sendEmail) {
						return true;
					}
					let isVisibleNotNone = this.model.visibility !== AUDIENCE_STRINGS.NONE;
					let isAdditionalEmailsEmpty = !this.model.additionalEmails || this.model.additionalEmails.length === 0;
					let isEmailAllAudienceFalse = !this.model.additionalConfig.email_all_audience;

					return !(isVisibleNotNone && isAdditionalEmailsEmpty && isEmailAllAudienceFalse);
				})
			})
		],
		'additionalConfig.slack.workspace_id': validator('presence', {
				presence: true,
			disabled: computed('model.additionalConfig.slack.enabled', function(){
					const isSlackToggledOn = this.model.additionalConfig.slack?.enabled;
					return !isSlackToggledOn;
				})
			}),
		"additionalConfig.slack.channel_ids": validator('presence', {
			messageKey: 'fs.dashboard.announcements.multi_step_form.channel.channel_validation_message',
			presence: true,
			disabled: computed(`model.sendEmail`,`model.additionalEmails`, `model.visibility`, function() {
				//*This will not affect the existing announcement form as visibility "none" option is not available in existing announcement form, hence on the below condition always returns true.
				let isVisibleToNone = this.model.visibility===AUDIENCE_STRINGS.NONE;
				return !( isVisibleToNone && (!this.model.sendEmail || this.model.validations.attrs.additionalEmails.isInvalid));
			})
		})
});

export default class Announcement extends Model.extend(Validations) {
    @service currentAccount;
    @service moment;
    @attr('string') title;
    @attr('string') body;
    @attr('string') bodyHtml;
    @attr('number') createdById;
    @attr('string') state;

    @attr('string', {
        defaultValue() {
            return 'none';
        }
    }) visibility;

    @attr('raw', {
        defaultValue() {
            return A([])
        }
    }) additionalEmails;

    @attr('boolean') isRead;
    @attr('boolean') sendEmail;
    @attr("boolean", { defaultValue: false }) resendEmail;
    @attr('boolean') archived;
    @attr('raw') agentGroupIds;

    @attr('raw', {
        defaultValue() {
            return A([])
        }
    }) groupIds;

    @attr('raw', {
        defaultValue() {
            return A([])
        }
    }) departmentIds;

    @attr('date') createdAt;
    @attr('date') updatedAt;
    @attr('iso-date') visibleFrom;
    @attr('iso-date') visibleTill;

    @belongsTo('user') createdBy;
    @hasMany('group') groups;
    @hasMany('department') departments;
    @hasMany('agent-group') agentGroups;
    @fragment('fragments/announcement/additional-config') additionalConfig;

    @attr('number') workspaceId;
    @belongsTo('workspace', { async: true }) workspace;

    @attr('string') groupedVisibilityOptions;
		@attr('boolean') visibleInPortal;
		@attr('date') currentDateTime;

		//*The "CurrentDateTime" attribute has been included to re-validate schedule page validations on both schedule and publish pages.
		@attr('date', {
			defaultValue(model) {
					return model.moment.moment();
			}
	}) currentDateTime;


    markAsRead = memberAction({
        path: 'mark_as_read',
        type: 'POST'
    });
}
