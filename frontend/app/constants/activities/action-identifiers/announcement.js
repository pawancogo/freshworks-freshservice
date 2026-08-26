const announcementActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "delete_topic": () => {
            let transitionOption = { name: 'dashboard.announcement', models: action.content.url_params.id };

            this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, false, `'${action.content.title}'`);
            this.translationKey.push("delete_topic");
        },
        "new_topic": () => {
            let transitionOption = { name: 'dashboard.announcement', models: action.content.url_params.id };

            this.notablePath = this.generateNotablePathForEmber(this.actionURL, transitionOption, true, `'${action.content.title}'`);
            this.translationKey.push("new_topic");
        }
    }
    try {
        return identifierLiteral[action.type]();
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default announcementActionIdentifierLiteral
