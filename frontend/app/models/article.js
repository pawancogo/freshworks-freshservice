import Entity from 'freshservice/models/entity';
import { attr, belongsTo, hasMany } from "@ember-data/model";
import { inject as service } from '@ember/service';
import { validator, buildValidations } from 'ember-cp-validations';
import { A } from '@ember/array';
import { memberAction } from "ember-api-actions";
import Copyable from 'ember-data-copyable';
import { KEYWORDS_MAX_COUNT, KEYWORD_MAX_LENGTH, KEYWORD_MIN_LENGTH } from 'freshservice/constants/solutions/article';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { URL_REGEX } from 'freshservice/constants/app-constants';

const Validations = buildValidations({
	title: {
		validators: [
			validator('presence', true),
			validator('length', {
				min: 3,
				max: 240
			})
		]
	},
	description: {
		validators: [
			validator('presence', true),
			validator('rich-text-validator', {
				messageKey: 'fs.validation.required'
			})
		],
		disabled: computed('model.isArticleFromExternalUrl', function () {
			return Boolean(this.model.isArticleFromExternalUrl);
		})
	},
	translatedCategoryName: validator('presence', {
		presence: computed('model.parentId', function () {
			return (this.model.parentId) ? true : false;
		})
	}),
	translatedFolderName: validator('presence', {
		presence: computed('model.parentId', function () {
			return (this.model.parentId) ? true : false;
		})
	}),
	categoryId: validator('presence', true),
	folderId: validator('presence', true),
	status: validator('presence', true),
	tags: validator('custom-array-length-validator', {
		attributeName: 'tags',
		eleMaxLength: KEYWORD_MAX_LENGTH
	}),
	keywords: validator('custom-array-length-validator', {
		attributeName: 'keywords',
		maxLength: KEYWORDS_MAX_COUNT,
		eleMinLength: KEYWORD_MIN_LENGTH,
		eleMaxLength: KEYWORD_MAX_LENGTH
	}),
	url: {
		validators: [
			validator('presence', {
				presence: computed('model.isArticleFromExternalUrl', function () {
					return this.model.isArticleFromExternalUrl ? true : false;
				})
			}),
			validator('format', {
				messageKey: 'fs.validation.invalid_url_format',
				allowBlank: computed('model.isArticleFromExternalUrl', function () {
					return this.model.isArticleFromExternalUrl ? false : true;
				}),
				type: 'url',
				regex: URL_REGEX
			})
		]
	},
	reviewDate: validator('iso-date', { after: 'now' })
});

export default class ArticleModal extends Entity.extend(Validations, Copyable) {
	@service currentAccount;

	@attr('string') title;
	@attr('string') description;
	@attr('number') status;
	@attr('date') createdAt;
	@attr('date') updatedAt;
	@attr('number') thumbsUp;
	@attr('number') thumbsDown;
	@attr('number') views;
	@attr('number') insertedIntoTickets;
	@attr('number') position;
	@attr('number') articleType;
	@attr({}) author;
	@attr({}) version;
	@attr('number') folderId;
	@attr('string') folderName;
	@attr('string') modifiedBy;
	@attr('date') modifiedAt;
	@attr('number') userId;
	@attr('iso-date') reviewDate;
	@attr('boolean') expired;
	@attr('string') language;
	@attr('number') parentId;
	@attr('boolean') outdated;
	@attr('string') url;
	@attr('string') translatedCategoryName;
	@attr('string') translatedFolderName;
	@attr('number') approvalStatus;

	@attr('number') categoryId;
	@attr('string') categoryName;

	@attr('number') workspaceId;
	@attr('string') source;
	@attr('number') templateId;

	@attr('boolean') deleted;
	@attr('boolean', { defaultValue: false }) accessibleInPortal;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) translations;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) groupId;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) tags;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) keywords;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) cloudAttachments;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) version;

	@attr('number', { defaultValue: 0 }) childArticlesCount;

	@belongsTo('folder', { async: true }) folder;
	@belongsTo('category', { async: true }) category;

	@hasMany('attachment', { inverse: null }) attachments;
	@hasMany('cloudFile', { inverse: null }) cloudFiles;

	@belongsTo('article', { inverse: 'children', async: true }) parent;
	@hasMany('article', { inverse: 'parent', async: true }) children;
	@hasMany('approval', { inverse: null }) approvals;

	resetAnalytics = memberAction({
		path: 'reset_ratings'
	});

	sendForApproval = memberAction({
		path: 'send_for_approval',
		type: 'put'
	});

	outdateChildArticles = memberAction({
		path: 'outdate_child_articles',
		type: 'put'
	});

	get copyableOptions() {
		const attributesToCopy = ['description', 'articleType', 'tags', 'keywords', 'categoryId', 'folderId', 'cloudFiles'];

		const ignoreAttributes = [];

		this.eachAttribute((name) => {
			if (!attributesToCopy.includes(name)) {
				ignoreAttributes.push(name);
			}
		});

		this.eachRelationship((name) => {
			if (!attributesToCopy.includes(name)) {
				ignoreAttributes.push(name);
			}
		});

		return {
			ignoreAttributes
		};
	}

}
