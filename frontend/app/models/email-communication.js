import { A } from '@ember/array';
import { attr } from '@ember-data/model'
import { buildValidations, validator } from 'ember-cp-validations';
import { hasMany } from 'ember-data/relationships';
import { memberAction } from 'ember-api-actions';
import { inject as service } from '@ember/service';
import TrackRelationshipBase from './base/track-relationship-base';

const Validations = buildValidations(
    {
        subject: {
            validators: [
                validator('presence', {
                    presence: true,
                    ignoreBlank: true,
                }),
                validator('length', { min: 1, max: 255 })
            ]
        },
        description: [
            validator('presence', true),
            validator('rich-text-validator', {
                messageKey: 'fs.validation.required'
            })
        ],
        notify: validator('custom-array-length-validator', {
            attributeName: 'notify',
            maxLength: 50,
            minLength: 1,
        })
    }
);

export default class EmailcommunicationModel extends TrackRelationshipBase.extend(Validations) {
    @service currentUser;

    @attr('string') subject;
    @attr('raw', {
        defaultValue() {
            return A([])
        }
    }) notify;
    @attr('string') description;
    @hasMany('attachment', { async: false, inverse: null }) attachments;
    @hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
    @attr('raw', { defaultValue: () => A([]) }) communication_channels;
    @attr('raw', { defaultValue: () => A([]) }) sharedAttachments;
    @attr('number') senderId;
    @attr('string') senderEmail;
    @attr('string') channelType;
    @attr('number') displayId;
    @attr('number', { readOnly: true }) communicationId;
    @attr('date', { readOnly: true }) createdAt;
    @attr('string') message;
    @attr('raw', { defaultValue: () => {} }) bannerImageUrl;

    emailPreview = memberAction({
        path: 'preview',
        type: 'post',
        urlType: 'createRecord',
        before() {
            return this.serialize();
        }

    });

    get userName() {
        return " " + this.currentUser.userName + " " + (this.currentUser.userLastname ? this.currentUser.userLastname : '');
    }
}
