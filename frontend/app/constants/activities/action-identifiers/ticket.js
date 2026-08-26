const ticketActionIdentifierLiteral = function(actionType, action) {
    const identifierLiteral = {
        "property_update": () => {
            this.propertyUpdateActionTranslator(action);
            
            return this.generateContent({notable_path: this.notablePath, data: this.data});
        },
        "tickets_timesheet": () => {
            this.ticketTimesheetActionTranslator(action.content.timesheet);
            
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "note": () => {
            this.ticketConvoActionTranslator(action);

            return this.generateContent({convo_path: this.convoPath, notable_path: this.notablePath, to_emails: this.toEmails});
        },
        "requested_item_deleted": (content) => {
            this.translationKey.push("requested_item.deleted");
            return this.generateContent({notable_path: this.notablePath, item_name: `'${content.item_name}'`});
        },
        "requested_item_initial": (content) => {
            this.translationKey.push("requested_item.initial");
            return this.generateContent({notable_path: this.notablePath, item_name: `'${content.item_name}'`});
        },
        "requested_item_stage": (content) => {
            this.translationKey.push("requested_item.stage");
            return this.generateContent({notable_path: this.notablePath, item_name: `'${content.item_name}'`, stage: `'${content.stage}'`});
        },
        "new_ticket": () => {
            this.translationKey.push("new_ticket");
            return this.generateContent({notable_path: this.notablePath});
        },
        "deleted": () => {
            this.translationKey.push("deleted");
            return this.generateContent({notable_path: this.notablePath});
        },
        "restored": () => {
            this.translationKey.push("restored");
            return this.generateContent({notable_path: this.notablePath});
        },
        "schedule_meeting": () => {
            this.translationKey.push("schedule_meeting");
            return this.generateContent({notable_path: this.notablePath});
        },
        "execute_scenario": () => {
            this.translationKey.push("execute_scenario");
            return this.generateContent({notable_path: this.notablePath, data: `'${action.content.scenario_name}'`});
        },
        "logged_user_ticket": () => {
            this.translationKey.push("logged_user_ticket");
            this.data = `<a href="/users/${action.content.responder.id}" data-pjax="#body-container">${action.content.responder.data}</a>`;
            return this.generateContent({notable_path: this.notablePath, data: this.data});
        },
        "incident_link_problem": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "incident_detach_problem": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "incident_caused_detach": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "incident_caused_link": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "incident_initiate_detach": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "incident_initiate_link": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
            return this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath});
        },
        "project_link_incident": () => {
            this.translationKey.push("linked_to_project");
            return this.generateContent({notable_path: this.notablePath});
        },
        "project_detach_incident": () => {
            this.translationKey.push("detached_from_project");
            return this.generateContent({notable_path: this.notablePath});
        },
        "ticket_split_source": () => {
            this.translationKey.push("ticket_split");

            const id = action.content.source_ticket_id;
            const title = `${action.content.title}(#${id})`;
            const transitionOption = {
                name: this.emberActionRoute, 
                models: id,
            };

            const otherTicket = this.emberActionRoute && this.enabledFeatures.isEmberDetailEnabled
                ?   this.generateNotablePathForEmber(this.actionURLTemplate(id), transitionOption, id, title)
                :   this.generateNotablePath(this.actionURLTemplate(id), id, title);

            return this.generateContent({notable_path: this.notablePath, other_ticket_path: otherTicket});
        },
        "ticket_merge_target": () => {
            this.translationKey.push("ticket_merge");

            const id = action.content.target_ticket_id;
            const title = `${action.content.title}(#${id})`;
            const transitionOption = {
                name: this.emberActionRoute, 
                models: id,
            };
            
            const otherTicket = this.emberActionRoute && this.enabledFeatures.isEmberDetailEnabled
                ?   this.generateNotablePathForEmber(this.actionURLTemplate(id), transitionOption, id, title)
                :   this.generateNotablePath(this.actionURLTemplate(id), id, title);
            
            return this.generateContent({notable_path: this.notablePath, other_ticket_path: otherTicket});
        }
    }
    try {
        return identifierLiteral[actionType](action.content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default ticketActionIdentifierLiteral;
