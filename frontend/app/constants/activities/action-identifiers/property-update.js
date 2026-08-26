const PropUpdateActionIdentifierLiteral = function(actionType, content) {
    const identifierLiteral = {
        "status_name": (content) => {
            this.translationKey.push("status_change");
            this.data = `<b>${content.status_name}</b>`;
        },
        "priority_name": (content) => {
            this.translationKey.push("priority_change");
            this.data = `<b>${content.priority_name}</b>`;
        },
        "urgency_name": (content) => {
            this.translationKey.push("urgency_change");
            this.data = `<b>${content.urgency_name}</b>`;
        },
        "impact_name": (content) => {
            this.translationKey.push("impact_change");
            this.data = `<b>${content.impact_name}</b>`;
        },
        "source_name": (content) => {
            this.translationKey.push("source_change");
            this.data = `<b>${content.source_name}</b>`;
        },
        "ticket_type": (content) => {
            this.translationKey.push("ticket_type_change");
            this.data = `<b>${content.ticket_type}</b>`;
        },
        "category_name": (content) => {
            this.translationKey.push("category_change");
            this.data = `<b>${content.category_name}</b>`;
        },
        "sub_category_name": (content) => {
            this.translationKey.push("sub_category_change");
            this.data = `<b>${content.sub_category_name}</b>`;
        },
        "item_category_name": (content) => {
            this.translationKey.push("item_category_change");
            this.data = `<b>${content.item_category_name}</b>`;
        },
        "responder": (content) => {
            if (content.responder.id === null) {
                this.translationKey.push("assigned_to_nobody");
            } else {
                content.responder.reassigned ? this.translationKey.push("reassigned") : this.translationKey.push("assigned");
                this.data = `<a href="/users/${content.responder.id}" data-pjax="#body-container">${content.responder.data}</a>`;
            }
        },
        "group_name": (content) => {
            if (content.group_name === null) {
                this.translationKey.push("group_change_none");
            } else {
                this.translationKey.push("group_change");
                this.data = `<b>${content.group_name}</b>`;
            }
        },
        "department_name": (content) => {
            content.msp_enabled ? this.translationKey.push("department_updated_msp") : this.translationKey.push("department_updated");
            this.data = `<b>${content.department_name}</b>`;
        },
        "due_by": (content) => {
            this.translationKey.push("due_date_updated");
            this.data = `<b>${content.due_by}</b>`;
        },
        "planned_start_date": (content) => {
          if(content.planned_start_date === null) {
              this.translationKey.push("planned_start_date_change_none");
          } else {
              this.translationKey.push("planned_start_date_change");
              this.data = `<b>${content.planned_start_date}</b>`;
          }
        },
        "planned_end_date": (content) => {
          if(content.planned_end_date === null) {
              this.translationKey.push("planned_end_date_change_none");
          } else {
              this.translationKey.push("planned_end_date_change");
              this.data = `<b>${content.planned_end_date}</b>`;
          }
        },
        "planned_effort": (content) => {
          if(content.planned_effort === null) {
              this.translationKey.push("planned_effort_change_none");
          } else {
              this.translationKey.push("planned_effort_change");
              this.data = `<b>${content.planned_effort}</b>`;
          }
        },
        "change_type_name": (content) => {
            this.translationKey.push("change_type_change");
            this.data = `<b>${content.change_type_name}</b>`;
        },
        "start_date": (content) => {
            if(content.start_date === null) {
                this.translationKey.push("planned_start_date_change_none");
            } else {
                this.translationKey.push("planned_start_date_change");
                this.data = `<b>${content.start_date}</b>`;
            }
        },
        "end_date": (content) => {
            if(content.end_date === null) {
                this.translationKey.push("planned_end_date_change_none");
            } else {
                this.translationKey.push("planned_end_date_change");
                this.data = `<b>${content.end_date}</b>`;
            }
        },
        "risk_type": (content) => {
            this.translationKey.push("risk_type_change");
            this.data = `<b>${content.risk_type}</b>`;
        }
    }
    try {
        return identifierLiteral[actionType](content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default PropUpdateActionIdentifierLiteral;
