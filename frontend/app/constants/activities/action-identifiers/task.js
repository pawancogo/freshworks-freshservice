const taskActionIdentifierLiteral = function(actionType, content) {
    const identifierLiteral = {
        "task_assigned_nobody": () => {
            this.translationKey.push("assigned_to_nobody");
        },
        "task_assigned": (content) => {
            this.translationKey.push("assigned");
            this.data = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
        },
        "task_reassigned": (content) => {
            this.translationKey.push("reassigned");
            this.data = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
        },
        "task_restored": () => {
            this.translationKey.push("restored");
        },
        "task_deleted": () => {
            this.translationKey.push("deleted");
        },
        "task_due_date_change": (content) => {
            this.translationKey.push("due_date_change");
            this.data = `<b>${content.due_date}</b>`;
        },
        "task_new": () => {
            this.translationKey.push("new");
        },
        "task_status_change": (content) => {
            this.translationKey.push("status_change");
            this.data = `<b>${content.status_name}</b>`;
        },
        "task_planned_start_date_change": (content) => {
            if (content.planned_start_date === null) {
                this.translationKey.push("planned_start_date_change_none");
            } else {
                this.translationKey.push("planned_start_date_change");
                this.data = `<b>${content.planned_start_date}</b>`;
            }
        },
        "task_planned_end_date_change": (content) => {
            if (content.planned_end_date === null) {
                this.translationKey.push("planned_end_date_change_none");
            } else {
                this.translationKey.push("planned_end_date_change");
                this.data = `<b>${content.planned_end_date}</b>`;
            }
        },
        "task_planned_effort_change": (content) => {
          if (content.planned_effort === null) {
              this.translationKey.push("planned_effort_change_none");
          } else {
              this.translationKey.push("planned_effort_change");
              this.data = `<b>${content.planned_effort}</b>`;
          }
        },
        "task_group_change": (content) => {
            this.translationKey.push("group_change");
            this.data = `<b>${content.group_name}</b>`;
        }
    }
    try {
        return identifierLiteral[actionType](content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default taskActionIdentifierLiteral;
