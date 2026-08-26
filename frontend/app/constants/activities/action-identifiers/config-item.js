const ciActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "new_item": () => {
            this.translationKey.push("new");
            this.ci = "asset";
        },
        "deleted": () => {
            this.translationKey.push("deleted");
            this.data = `'${action.content.name}'`;
        },
        "location_assigned": () => {
            if(action.content.location === null) {
                this.translationKey.push("location_assigned_to_none");
            } else {
                this.translationKey.push("location_assigned");
                this.data = `<b>${action.content.location}</b>`;
            }
        },
        "location_reassigned": () => {
            this.translationKey.push("location_reassigned");
            this.data = `<b>${action.content.location}</b>`;
        },
        "department_assigned": () => {
            if(action.content.department === null) {
                if(action.content.msp_enabled)
                    this.translationKey.push("department_assigned_to_none_msp")
                else
                    this.translationKey.push("department_assigned_to_none");
            } else {
                this.translationKey.push("department_assigned");
                this.data = `<a href="/groups/${action.content.department.id}" data-pjax="#body-container">${action.content.department.name}</a>`;
            }
        },
        "department_reassigned": () => {
            this.translationKey.push("department_reassigned");
            this.data = `<a href="/groups/${action.content.department.id}" data-pjax="#body-container">${action.content.department.name}</a>`;
        },
        "group_assigned": () => {
            if(action.content.group === null) {
                this.translationKey.push("group_assigned_to_none");
            } else {
                this.translationKey.push("group_assigned");
                this.data = `<a href="/groups/${action.content.group.id}/edit" data-pjax="#body-container">${action.content.group.name}</a>`;
            }
        },
        "user_assigned": () => {
            if(action.content.responder.id === null) {
                this.translationKey.push("user_assigned_to_none");
            } else {
                action.content.responder.reassigned ? this.translationKey.push("user_reassigned") : this.translationKey.push("user_assigned");
                this.data = `<a href="/users/${action.content.responder.id}" data-pjax="#body-container">${action.content.responder.data}</a>`;
            }
        },
        "new_relationship": () => {
            if(action.content.assoc_model_name) {
                this.notablePath = `'${this.notablePath}`;
                this.data = `<b>${action.content.relationship} ${action.content.assoc_model_name}'</b>`;
                if(action.content.assoc_model_type) {
                    this.assoc_model_type = this.intl.t(`fs.activities.config_item.relationship.${action.content.assoc_model_type}`);
                }
                this.translationKey.push("new_relationship_with_type");
            } else {
                this.data = `<b>'${action.content.relationship}'</b>`;
                this.translationKey.push("new_relationship");
            }
        },
        "relationship_deleted": () => {
            if(action.content.assoc_model_name) {
                this.notablePath = `'${this.notablePath}`;
                this.data = `<b>${action.content.relationship} ${action.content.assoc_model_name}'</b>`;
                if(action.content.assoc_model_type) {
                    this.assoc_model_type = this.intl.t(`fs.activities.config_item.relationship.${action.content.assoc_model_type}`);
                }
                this.translationKey.push("relationship_deleted_with_type");
            } else {
                this.data = `<b>'${action.content.relationship}'</b>`;
                this.translationKey.push("relationship_deleted");
            }
        },
        "impact_changed": () => {
            this.translationKey.push("impact_changed");
            this.data = `<b>${action.content.business_impact}</b>`;
        },
        "state_changed": () => {
            this.translationKey.push("state_changed");
            this.data = `<b>${action.content.asset_state}</b>`;
        },
        "ci_dissociated": () => {
            this.translationKey.push("ci_dissociated");
            this.ci = `<a href="/cmdb/items/${action.content.ci_path.display_id}" data-pjax="#body-container">${action.content.ci_path.name}</a>`;
            this.notablePath = `'${this.notablePath}'`;
        },
        "ci_associated": () => {
            this.translationKey.push("ci_associated");
            this.ci = `<a href="/cmdb/items/${action.content.ci_path.display_id}" data-pjax="#body-container">'${action.content.ci_path.name}'</a>`;
            this.notablePath = `'${this.notablePath}'`;
        },
        "association_deleted": () => {
            this.translationKey.push("ci_association_deleted");
            this.ci = `<a href="/cmdb/items/${action.content.ci_path.display_id}" data-pjax="#body-container">'${action.content.ci_path.name}'</a>`;
            this.notablePath = `'${this.notablePath}'`;
        }
    }
    try {
        return identifierLiteral[action.type]();
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default ciActionIdentifierLiteral;
