const pcrActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "new_change": () => {
            this.translationKey.push("new");
        },
        "new_problem": () => {
            this.translationKey.push("new");
        },
        "new_release": () => {
            this.translationKey.push("new");
        },
        "deleted": () => {
            this.translationKey.push("deleted");
        },
        "restored": () => {
            this.translationKey.push("restored");
        },
        "changes_timesheet": () => {
            this.translationKey.push("timesheet_new");
            this.itilCommentPath = `<a href="${this.actionURL}#timesheets" data-pjax="#body-container">Timesheet</a>`;
        },
        "problems_timesheet": () => {
            this.translationKey.push("timesheet_new");
            this.itilCommentPath = this.conditionalTransition(`${this.actionURL}?current_tab=timesheets`, `${this.actionURL}#timesheets`, 'Timesheet', {current_tab: 'timesheets'});
        },
        "releases_timesheet": () => {
            this.translationKey.push("timesheet_new");
            this.itilCommentPath = `<a href="${this.actionURL}#timesheets" data-pjax="#body-container">Timesheet</a>`;
        },
        "article_added": () => {
            this.translationKey.push("article.new");
        },
        "article_deleted": () => {
            this.translationKey.push("article.deleted");
        },
        "cause_added": () => {
            this.translationKey.push("cause.new");
        },
        "cause_deleted": () => {
            this.translationKey.push("cause.deleted");
        },
        "symptom_added": () => {
            this.translationKey.push("symptom.new");
        },
        "symptom_deleted": () => {
            this.translationKey.push("symptom.deleted");
        },
        "rollout_plan_added": () => {
            this.translationKey.push("rollout_plan.new");
        },
        "rollout_plan_deleted": () => {
            this.translationKey.push("rollout_plan.deleted");
        },
        "backout_plan_added": () => {
            this.translationKey.push("backout_plan.new");
        },
        "backout_plan_deleted": () => {
            this.translationKey.push("backout_plan.deleted");
        },
        "impact_added": () => {
            this.translationKey.push("impact.new");
        },
        "impact_deleted": () => {
            this.translationKey.push("impact.deleted");
        },
        "reason_added": () => {
            this.translationKey.push("reason.new");
        },
        "reason_deleted": () => {
            this.translationKey.push("reason.deleted");
        },
        "build_plan_added": () => {
            this.translationKey.push("build_plan.new");
        },
        "build_plan_deleted": () => {
            this.translationKey.push("build_plan.deleted");
        },
        "test_plan_added": () => {
            this.translationKey.push("test_plan.new");
        },
        "test_plan_deleted": () => {
            this.translationKey.push("test_plan.deleted");
        },
        "logged_user_change": () => {
            this.translationKey.push("logged_user_change");
            this.data = `<a href="${action.content.responder.id}" data-pjax="#body-container">${action.content.responder.data}</a>`
        },
        "logged_user_problem": () => {
            this.translationKey.push("logged_user_problem");
            this.data = `<a href="${action.content.responder.id}" data-pjax="#body-container">${action.content.responder.data}</a>`
        },
        "itil_note_added": () => {
            this.translationKey.push("note.new");
            this.itilCommentPath = this.conditionalTransition(`${this.actionURL}?current_tab=notes`, `${this.actionURL}#notes`,
                'Note', {current_tab: 'notes'});
        },
        "itil_note_deleted": () => {
            this.translationKey.push("note.deleted");
            this.itilCommentPath = this.conditionalTransition(`${this.actionURL}?current_tab=notes`, `${this.actionURL}#notes`,
                'Note', {current_tab: 'notes'});
        },
        "property_update": () => {
            return this.propertyUpdateActionTranslator(action);
        },
        "problem_link_change": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "problem_detach_change": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "change_link_problem": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "change_detach_problem": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_link_problem": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_detach_problem": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "change_link_release": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "change_detach_release": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_caused_detach": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_caused_link": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_initiate_detach": () => {
            this.itilCommentPath = this.detachCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "incident_initiate_link": () => {
            this.itilCommentPath = this.linkCommentTypeIdentifier(action.content.comment_type, this.actionURL);
        },
        "project_link_change": () => {
            this.translationKey.push("linked_to_project");
        },
        "project_detach_change": () => {
            this.translationKey.push("detached_from_project");
        }
    }
    try {
        return identifierLiteral[action.type]();
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default pcrActionIdentifierLiteral;
