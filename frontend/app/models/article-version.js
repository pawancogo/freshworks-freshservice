import Model from '@ember-data/model';
import { attr, belongsTo, hasMany } from "@ember-data/model";
import { memberAction } from 'ember-api-actions';
import { validator, buildValidations } from 'ember-cp-validations';
import { inject as service } from '@ember/service';

const nameErrorMsg = function() {
	let { intl } = this.model;
	let versionNameLabel = intl.t('fs.solutions.versions.card.name_label');
	return intl.t('fs.validation.custom_array_length_validation.element_min_length', { attr_name: versionNameLabel, element_min_length: 3 });
};

const Validations = buildValidations({
  name: {
		validators: [
			validator('presence', true),
			validator('length', {
				min: 3,
				max: 60,
				message: nameErrorMsg
			})
		]
	}
});

export default class ArticleVersionModel extends Model.extend(Validations) {
	@service intl;
	@service solutions;
	@service router;

	@attr('string') name;

	@attr('string', { readOnly: true }) title;
	@attr('string', { readOnly: true }) description;

	@belongsTo('article', { async: false, inverse: null }) article;

	@attr('string', { readOnly: true }) status;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) restoredFrom;

	@hasMany('attachment', { inverse: null }) attachments;
	@hasMany('cloudFile', { inverse: null }) cloudFiles;

	@attr('date') createdAt;
	@belongsTo('user', { inverse: null }) updatedBy;
	@belongsTo('user', { inverse: null }) createdBy;

	@hasMany('article-version', { inverse: null, async: false }) childVersions;
	@belongsTo('article-version', { inverse: null, async: false }) parentVersion;
	@belongsTo('article-version', { inverse: null, async: true }) publishedVersion;

	get isActive() {
		return +this.article?.version.id === +this.id;
	}

	get versionUrl() {
		const queryParams = { version_id: this.id };
		if(this.solutions.hasMultiLingual) {
			queryParams.language = this.article.language;
		}
		const url = this.router.urlFor('solutions.articles.versions', this.article.id, {
			queryParams
		});
		return `${window.location.origin}${url}`;
	}

	get isDraft() {
		return this.status === 'draft';
	}

	get isPublished() {
		return this.status === 'published';
	}

	get hasParent() {
		return !!this.parentVersion;
	}

	restore = memberAction({
		'path': 'restore',
		'type': 'POST',
		'urlType': 'findRecord'
	});
}
