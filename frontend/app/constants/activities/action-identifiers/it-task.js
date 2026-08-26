const itTaskActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "task_due_date": (content) => {
            this.translationKey.push("due_date");
            return this.generateContent({notable_path: this.notablePath, due_date: content.due_date});
        },
        "task_start_date": (content) => {
            this.translationKey.push("start_date");
            return this.generateContent({notable_path: this.notablePath, start_date: content.start_date});
        },
        "task_file_added": (content) => {
            this.translationKey.push("file_added");
            return this.generateContent({notable_path: this.notablePath, count: content.count, noun: content.noun});
        },
        "task_file_removed": (content) => {
            this.translationKey.push("file_removed");
            return this.generateContent({notable_path: this.notablePath, file_name: content.file_name});
        },
        "task_comment": () => {
            this.translationKey.push("new_comment");
            return this.generateContent({notable_path: this.notablePath});
        },
        "task_owner": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("owner");
            return this.generateContent({notable_path: this.notablePath, user_name: userName, noun: content.noun});
        },
        "predecessor_add": (content) => {
            const taskName = `<a href="${this.actionURL}#tasks" data-pjax="#body-container">${content.task_name}</a>`;
            this.translationKey.push("predecessor_added");
            return this.generateContent({notable_path: this.notablePath, task_name: `'${taskName}'`, });
        },
        "predecessor_remove": (content) => {
            const taskName = `<a href="${this.actionURL}#tasks" data-pjax="#body-container">${content.task_name}</a>`;
            this.translationKey.push("predecessor_removed");
            return this.generateContent({notable_path: this.notablePath, task_name: `'${taskName}'`, });
        },
        "successor_add": (content) => {
            const taskName = `<a href="${this.actionURL}#tasks" data-pjax="#body-container">${content.task_name}</a>`;
            this.translationKey.push("successor_added");
            return this.generateContent({notable_path: this.notablePath, task_name: `'${taskName}'`, });
        },
        "successor_remove": (content) => {
            const taskName = `<a href="${this.actionURL}#tasks" data-pjax="#body-container">${content.task_name}</a>`;
            this.translationKey.push("successor_removed");
            return this.generateContent({notable_path: this.notablePath, task_name: `'${taskName}'`, });
        },
        "task_status": (content) => {
            this.translationKey.push("status");
            return this.generateContent({notable_path: this.notablePath, status_name: content.status_name});
        },
        "task_title": () => {
            this.translationKey.push("title");
            return this.generateContent({notable_path: this.notablePath});
        },
        "watcher_add": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("watcher_added");
            return this.generateContent({notable_path: this.notablePath, user_name: userName});
        },
        "watcher_remove": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("watcher_removed");
            return this.generateContent({notable_path: this.notablePath, user_name: userName});
        },
        "proj_ts_initial": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("time_sheets.initial");
            return this.generateContent({notable_path: this.notablePath, info: content.info, user_name: userName, executed_at: content.executed_at});
        },
        "proj_ts_deleted": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("time_sheets.deleted");
            return this.generateContent({user_name: userName, executed_at: content.executed_at});
        },
        "proj_ts_spent": (content) => {
            this.translationKey.push("time_sheets.time_spent");
            return this.generateContent({time_spent: content.time_spent});
        },
        "proj_ts_running": (content) => {
            const userName = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            this.translationKey.push("time_sheets.timer_running");
            return this.generateContent({noun: content.noun, executed_at: content.executed_at, user_name: userName});
        }
    }
    try {
        return identifierLiteral[action.type](action.content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default itTaskActionIdentifierLiteral;
