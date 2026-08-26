import {
	create,
	collection
} from 'ember-cli-page-object';

const serviceCreateForm = create({
	scope: '[data-test-field-name="create-service-form"]',
	name: {
		scope: '[name="service[name]"]',
	},
	health: {
		scope: '[data-test-field-name="typeFields.health_11"] .ember-basic-dropdown'
	},
	type: {
		scope: '[data-test-field-name="assetTypeId"] .ember-basic-dropdown'
	},
	workspace: {
		scope: '[formserv-field-name="workspaceId"] .ember-basic-dropdown',
		name: {
			scope: '.ws-name'
		},
		error: {
			scope: '.form-field--errors'
		}
	},
	group: {
		scope: '[data-test-field-name="groupId"] .ember-basic-dropdown'
	},
	impact: {
		scope: '[data-test-field-name="impact"] .ember-basic-dropdown'
	},
	agent: {
		scope: '[data-test-field-name="agentId"] .ember-basic-dropdown'
	},
	levels: {
		first: {
			scope: '[data-test-field-name="typeFields.level1_11"] .ember-basic-dropdown'
		},
		second: {
			scope: '[data-test-field-name="typeFields.level2_11"] .ember-basic-dropdown'
		},
		third: {
			scope: '[data-test-field-name="typeFields.level3_11"] .ember-basic-dropdown'
		}
	},
	customDateTime: {
		date: {
			scope: '[data-test-field-name="typeFields.untitled_11"] .date-text-field'
		},
		time: {
			scope: '[data-test-field-name="typeFields.untitled_11"] .time-picker-wrapper .ember-basic-dropdown'
		}
	},
	validation: {
		name: {
			scope: '[data-test-field-name="name"] .form-field--errors'
		},
		workspace: {
			scope: '[formserv-field-name="workspaceId"] .form-field--errors'
		}
	},
	customDropdown: {
		scope: '[data-test-field-name="typeFields.custom_dropdown"] .ember-basic-dropdown'
	}
});

const serviceCreateAttachment = create({
	scope: '[data-test-id="service-form-attached-files"]',
	selectList: {
		scope: '.ember-basic-dropdown',
		file: {
			scope: '#attach_file'
		}
	},
	fileList: collection('.list-file-item'),
	file: {
		scope: 'a.file span'
	},
	remove: {
		scope: 'button.delete-file'
	}
});

const serviceCreateFooter = create({
	save: {
		scope: 'button[data-test-id="new-service-save-btn"]'
	},
	cancel: {
		scope: 'button[data-test-id="modal-cancel"]'
	}
});

export {
	serviceCreateForm,
	serviceCreateAttachment,
	serviceCreateFooter
}

