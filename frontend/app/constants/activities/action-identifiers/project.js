const projectActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "clone_project": (content) => {
            this.translationKey.push("clone");
            return this.generateContent({notable_path: this.notablePath, project_title: content.project_title});
        },
        "deleted": () => {
            this.translationKey.push("deleted");
            return this.generateContent({notable_path: this.notablePath});
        },
        "project_end_date_update": (content) => {
            this.translationKey.push("end_date");
            return this.generateContent({notable_path: this.notablePath, end_date_updated: content.end_date_updated});
        },
        "project_start_date_update": (content) => {
            this.translationKey.push("start_date");
            return this.generateContent({notable_path: this.notablePath, start_date_updated: content.start_date_updated});
        },
        "project_priority_update": (content) => {
            this.translationKey.push("priority");
            return this.generateContent({notable_path: this.notablePath, priority_name: content.priority_name});
        },
        "project_status_update": (content) => {
            this.translationKey.push("status");
            return this.generateContent({notable_path: this.notablePath, status_name: content.status_name});
        },
        "file_added": (content) => {
            this.translationKey.push("file_added");
            return this.generateContent({notable_path: this.notablePath, count: content.count, noun: content.noun});
        },
        "file_removed": (content) => {
            this.translationKey.push("file_removed");
            return this.generateContent({notable_path: this.notablePath, file_name: content.file_name});
        },
        "change_link_project": () => {
            this.translationKey.push("linked_to_change");
            return this.generateContent({notable_path: this.notablePath});
        },
        "incident_link_project": () => {
            this.translationKey.push("linked_to_incident");
            return this.generateContent({notable_path: this.notablePath});
        },
        "change_detach_project": () => {
            this.translationKey.push("detached_from_change");
            return this.generateContent({notable_path: this.notablePath});
        },
        "incident_detach_project": () => {
            this.translationKey.push("detached_from_incident");
            return this.generateContent({notable_path: this.notablePath});
        },
        "member_added": (content) => {
            this.translationKey.push("member_added");
            return this.generateContent({notable_path: this.notablePath, count: content.count, noun: content.noun});
        },
        "member_removed": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("member_removed");
            return this.generateContent({notable_path: this.notablePath, user_name: userName});
        },
        "new_project": () => {
            this.translationKey.push("new");
            return this.generateContent({notable_path: this.notablePath});
        },
        "project_owner": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("owner");
            return this.generateContent({notable_path: this.notablePath, user_name: userName});
        },
        "restored": () => {
            this.translationKey.push("restored");
            return this.generateContent({notable_path: this.notablePath});
        },
        "project_title": () => {
            this.translationKey.push("title");
            return this.generateContent({notable_path: this.notablePath});
        },
        "task_initial": (content) => {
            this.translationKey.push("task.initial");
            return this.generateContent({notable_path: this.notablePath, type: content.type, task_name: `'${content.task_name}'`, mod: content.mod});
        },
        "task_deleted": (content) => {
            this.translationKey.push("task.deleted");
            return this.generateContent({notable_path: this.notablePath, type: content.type, task_name: `'${content.task_name}'`, mod: content.mod});
        },
    }
    try {
        return identifierLiteral[action.type](action.content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default projectActionIdentifierLiteral;
