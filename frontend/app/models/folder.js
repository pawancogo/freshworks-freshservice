import classic from 'ember-classic-decorator';
import Entity from 'freshservice/models/entity';
import { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { A } from '@ember/array';
import { computed } from '@ember/object';
import { equal } from '@ember/object/computed';
import { fragment } from 'ember-data-model-fragments/attributes';
import { VISIBILITY_OPTION_FIELD_MAP } from 'freshservice/constants/solutions/folder';
import { memberAction, serializeAndPush } from 'ember-api-actions';
import { inject as service } from '@ember/service';

const DEPARTMENTS = '4';
const AGENT_GROUPS = '5';
const REQUESTER_GROUPS = '6';

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', {
				min: 1,
				max: 255
			})
		]
	},
	//parentId: validator('presence', true), It can be empty
	categoryId: validator('presence', true),
	visibility: validator('presence', {
		presence: true,
		disabled: computed('model.parentId', function(){
      return Boolean(this.model.parentId);
    })
	}),
	departmentIds: validator('presence', {
		presence: computed('model.visibility', function(){
			return this.model.visibility === DEPARTMENTS;
		}),
		disabled: computed('model.parentId', function(){
      return Boolean(this.model.parentId);
    })
	}),
	groupIds: validator('presence', {
		presence: computed('model.visibility', function(){
			return this.model.visibility === AGENT_GROUPS;
		}),
		disabled: computed('model.parentId', function(){
      return Boolean(this.model.parentId);
    })
	}),
	requesterGroupIds: validator('presence', {
		presence: computed('model.visibility', function(){
			return this.model.visibility === REQUESTER_GROUPS;
		}),
		disabled: computed('model.parentId', function(){
      return Boolean(this.model.parentId);
    })
	}),
	workspaceIds:validator('presence', {
		presence: computed('model.visibility', function() {
				return this.model.visibility === VISIBILITY_OPTION_FIELD_MAP.workspaceIds;
		}),
		disabled: computed('model.parentId', function(){
			return Boolean(this.model.parentId);
		})
	}),
	portalIds: validator('presence', {
		presence: equal('model.portalAccessMode', 'specific'),
		messageKey: 'fs.validation.field_required'
	})
});

@classic
export default class Folder extends Entity.extend(Validations) {

	@service solutions;

	@attr('string') name;
	@attr('string') description;
	@attr('number') position;
	@attr('string') createdAt;
	@attr('string') updatedAt;
	@attr('boolean') defaultFolder;
	@attr('number') categoryId;
	@attr('string') categoryName;
	@attr('string') visibility;
	@attr() workspaceIds;
	@attr('string') parentId;
	@belongsTo('folder', { async: true, inverse: null }) parent;
	@attr('boolean') hasSubfolders;
	@attr('boolean', { defaultValue: false }) accessibleInPortal;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: true }) workspace;

	@attr('string', { defaultValue: 'all' }) portalAccessMode;
	@attr('raw', {
		defaultValue() {
			return A([]);
		}
	}) portalIds;

	@attr('raw', {
		defaultValue() {
				return {}
		}
	}) translations;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) manageByGroupIds;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) departmentIds;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) groupIds;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) requesterGroupIds;

	@belongsTo('category') category;

	@computed('approvalSettings', 'approvalSettings.approverIds.length')
	get hasApproval() {
		if(this.approvalSettings && this.approvalSettings.approverIds.length) {
			return true;
		}
		return false;
	}

	@fragment('fragments/folderApproval', {
		defaultValue: {
			approvalType: undefined,
			approverIds: A([])
		}
	}) approvalSettings;

	getParentFolders = memberAction({
		path: 'parent-path',
		type: 'GET',
		urlType: 'findRecord',
		after: serializeAndPush
	});

	// For Article Table View - Disable select for folders
	get canSelect() {
		return false;
	}

	get displayName() {
		if(!this.solutions.isDefaultLanguage) {
			return this.translations[this.solutions.currentLang]?.name || this.name;
		}

		return this.name;
	}

	get displayDesc() {
		if(!this.solutions.isDefaultLanguage) {
			return this.translations[this.solutions.currentLang]?.description || this.description;
		}

		return this.description;
	}

}
