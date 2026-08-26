const activityTypeIdentifier = function(payload) {
    const identifierLiteral = {
        "Helpdesk::Ticket": () => {
            this.translationKey.push("tickets");
            this.isEmberDetailEnabled = true;
            this.actionURLTemplate = id => `/a/tickets/${id}`;
            this.actionURL = this.actionURLTemplate(payload.object_id);
            this.emberActionRoute = 'tickets.show.index';
            let transitionOption = { name: this.emberActionRoute, models: payload.object_id };

            this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, payload.object_id, payload.title);
            this.activeId = payload.object_id;

            payload.actions.forEach(action => {
                this.isTaskAction = this.checkIfTaskAction(action);

                if(this.isTaskAction) {

                    // NOTE: using this.generateContent outside the translator function since the params 'variables' is of a common structure

                    this.taskActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                } else {

                    // NOTE: using this.generateContent inside the translator function since the params 'variables' doesnot have a common structure

                    this.content = this.ticketActionTranslator(action);
                }
            });

            return this.content;
        },
        "Solution::Article": () => {
            this.translationKey.push("solutions.new");

            this.actionURL = `/a/solutions/articles/${payload.object_id}`;
            let transitionOption = { name: 'solutions.articles.show', models: payload.object_id };

            this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, payload.object_id, payload.title);

            return this.generateContent({notable_path: this.notablePath});
        },
        "User": () => {
            this.translationKey.push("user");

            payload.actions.forEach(action => {
                this.userName = `<a href="/users/${payload.object_id}" data-pjax="#body-container">${action.content.user_name}</a>`;
                this.userActionTranslator(action.type);
                this.content = this.generateContent({user_name: this.userName});
            });

            return this.content;
        },
        "Itil::Announcement": () => {
            this.translationKey.push("announcement");

            payload.actions.forEach(action => {
                this.actionURL = `/a/dashboard/announcements/${payload.object_id}`;
                this.announcementActionTranslator(action);
                this.content = this.generateContent({notable_path: this.notablePath});
            });

            return this.content;
        },
        "Itil::Change": () => {
            this.translationKey.push("change");
						this.actionURL = `/a/changes/${payload.object_id}`;
						this.emberActionRoute = 'changes.show.index';
						let transitionOption = { name: this.emberActionRoute, models: payload.object_id };
						this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, payload.object_id, payload.title);
            this.activeId = payload.object_id;
					  this.isEmberDetailEnabled = true;

            payload.actions.forEach(action => {
                this.isTaskAction = this.checkIfTaskAction(action);

                if(this.isTaskAction) {
                    this.taskActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                } else {
                    this.pcrActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                }
            });

            return this.content;
        },
        "Itil::Problem": () => {
            this.translationKey.push("problem");
            this.isEmberDetailEnabled = true;
            this.actionURL = `/a/problems/${payload.object_id}`;
            this.emberActionRoute = 'problems.show';
            let transitionOption = { name: this.emberActionRoute, models: payload.object_id };
            this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, payload.object_id, payload.title);
            this.activeId = payload.object_id;

            payload.actions.forEach(action => {
                this.isTaskAction = this.checkIfTaskAction(action);

                if(this.isTaskAction) {
                    this.taskActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                } else {
                    this.pcrActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                }
            });

            return this.content;
        },
        "Itil::Release": () => {
            this.translationKey.push("release");

            this.actionURL = `/itil/releases/${payload.object_id}`;
            this.notablePath = this.generateNotablePath(this.actionURL, payload.object_id, payload.title);

            payload.actions.forEach(action => {
                this.isTaskAction = this.checkIfTaskAction(action);

                if(this.isTaskAction) {
                    this.taskActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                } else {
                    this.pcrActionTranslator(action);
                    this.content = this.generateContent({notable_path: this.notablePath, itil_comment_path: this.itilCommentPath, data: this.data});
                }
            });

            return this.content;
        },
        "Cmdb::ConfigItem": () => {
            this.translationKey.push("config_item");

            this.actionURL = `/cmdb/items/${payload.object_id}`;
            this.notablePath = this.generateNotablePath(this.actionURL, payload.object_id, payload.title);

            payload.actions.forEach(action => {
                this.ciActionTranslator(action);
                this.content = this.generateContent({notable_path: this.notablePath, data: this.data, assoc_model_name: this.assoc_model_name, assoc_model_type: this.assoc_model_type, ci: this.ci});
            });

            return this.content;
        },
        "Cmdb::Contract": () => {
            this.translationKey.push("contract");

            this.actionURL = `/cmdb/contracts/${payload.object_id}`;
            this.notablePath = this.generateNotablePath(this.actionURL, payload.object_id, payload.title);

            payload.actions.forEach(action => {
                this.contractActionTranslator(action);
                this.content = this.generateContent({notable_path: this.notablePath, delegator_name: this.delegatorName, type: this.type, name: this.name, status: this.status});
            });

            return this.content;
        },
        "Itil::ItTask": () => {
            this.translationKey.push("project.task");

            payload.actions.forEach(action => {
                this.actionURL = (action.content.path ? action.content.path.split('/tasks')[0] : "");
                this.notablePath = this.generateNotablePath(this.actionURL, true, payload.title);
                this.content = this.itTaskActionTranslator(action);
            });

            return this.content;
        },
        "Project": () => {
            this.translationKey.push("project");

            payload.actions.forEach(action => {
                this.actionURL = action.content.path;
                this.notablePath = this.generateNotablePath(this.actionURL, payload.object_id, payload.title);
                this.content = this.projectActionTranslator(action);
            });

            return this.content;
        }
    }
    try {
        return identifierLiteral[payload.object_type]();
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default activityTypeIdentifier;
