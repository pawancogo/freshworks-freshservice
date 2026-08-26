window.BRSubFormConfig = {
    moveForm: {
        name: 'move_form',
        prefix: 'mvf_' + Date.now(), // unique prefix to avoid conflicts
        combinedActionPrefix: 'combined_',
        label: 'Move Form',
        formFields: {
            ticket: ['workspace_id', 'group_id', 'responder_id'],
            change: ['workspace_id', 'group_id', 'owner_id'],
            problem: ['workspace_id', 'group_id', 'owner_id']
        },
        conditionSupportedFields: {
            ticket: ['workspace_id'],
            change: ['workspace_id'],
            problem: ['workspace_id']
        },
        actionSupportedFields: {
            ticket: ['workspace_id', 'group_id', 'responder_id'],
            change: ['workspace_id', 'group_id', 'owner_id'],
            problem: ['workspace_id', 'group_id', 'owner_id']
        },
        supportedModules: ['ticket', 'change', 'problem'],
        getSerialize: function () {
            let obj = {};
            obj[this.combinedActionPrefix + this.prefix] = ['move', 'default'];
            obj[this.prefix] = ['move'];
            return obj;
        },
        getNormalize: function () {
            let obj = {};
            obj['move'] = this.prefix;
            obj['default,move'] = this.combinedActionPrefix + this.prefix;
            return obj;
        },
        getFieldName: function (fieldName, combined = false) {
            let fieldPrefix = combined ? this.combinedActionPrefix + this.prefix : this.prefix;
            return fieldPrefix + fieldName;
        }
    }
};