import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class IndexRoute extends Route {
    @service solutions;

    afterModel(model, transition) {
        if (this.solutions.hasMultiLingual && transition.targetName === "solutions.index.all_articles"
            && transition.from && transition.from.localName === "all_articles") {
            this.handleTransition(transition);
        }
    }

    handleTransition(transition) {
        const { language } = transition.from.queryParams;
        if(language === this.solutions.defaultLang && !this.solutions.isDefaultLanguage)
            return this.transitionTo('solutions.index.all_articles', 'untranslated');
        else if(language !== this.solutions.defaultLang && this.solutions.isDefaultLanguage)
            return this.transitionTo('solutions.index.all_articles', 'all_articles');
    }
}
