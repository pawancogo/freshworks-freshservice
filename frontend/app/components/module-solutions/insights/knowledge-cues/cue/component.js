import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import Table from 'ember-light-table';
import translatePaths from 'freshservice/utils/translate-path-value';
import { CUE_TICKET_TABLE_COLUMNS, CUE_TICKETS_TABLE_API } from 'freshservice/constants/solutions/knowledge-cue';
import { task } from 'ember-concurrency';
import { run } from '@ember/runloop';

export default class ModuleSolutionsInsightsKnowledgeCuesCueComponent extends Component {
    @service intl;
    @service fetch;
    @service flashMessages;
    @service router;
    @service currentUser;
    @tracked cue_response;
    @tracked page = 1;
    @tracked isHelpful = null;
    @tracked helpful = null;
    @tracked cueHelpfulModal = false;
    @tracked modalProperties = {};
    feedback = '';

    constructor() {     
        super(...arguments);
        if(this.args.model && this.args.model.knowledge_cue) {
            set(this, 'cue_response', this.args.model.knowledge_cue);
            set(this.cue_response, 'mentions_over_days', this.args.model.knowledge_cue.mentions_over_days || 90);
            set(this, 'helpful', this.cue_response.feedback.is_helpful);
        }  
    }

    get rows() {
        return this.cue_response.tickets ? this.cue_response.tickets.details : [];
    }
    
    get columns() {
        return translatePaths(CUE_TICKET_TABLE_COLUMNS, this.intl)
    }

    get table() {
        return Table.create({ columns: this.columns, rows: A(this.rows), enableSync: true });
    }
    
    get meta() {
        return this.cue_response.tickets && this.cue_response.tickets.meta;
    }

    get cue_id() {
        return this.router.currentRoute.params.cue_id;
    }

    get total_items() {
        const items = this.args.model.knowledge_cue.tickets ? this.args.model.knowledge_cue.tickets.meta.total_items : 0;
        return {
            count: items,
            limit: items > 50 ? '50+': items
        }
    }

    get publish_article_privilege() {
        return this.currentUser.privileges.indexOf('publish_solution') > -1;
    }

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.solutions.alias_name"),
				testId: 'module-solutions-alias-name',
				linkToPjax: {
					transitionTo: {
						name: "tickets.show.index",
						models: "all_articles"
					}
				}
			},
			{
				title: this.intl.t("fs.solutions.insights.title"),
				testId: 'module-solutions-insights-title',
				linkToPjax: {
					transitionTo: {
						name: "solutions.index.insights"
					}
				}
			},
			{
				title: this.cue_response.summary_text,
				testId: 'module-solutions-insights-cues-summary-text'
			}
		];
	}
    
    @(task(function* (page) {
        set(this, 'page', page);
        const CUE_API = `${CUE_TICKETS_TABLE_API}/${this.cue_id}?assigned=${this.args.model.isAssigned}&page=${this.page}`
        yield this.fetch.request(CUE_API,{
            method: 'GET'
        }).then(response => {
            set(this, 'cue_response', response.knowledge_cue)
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
        })
    }).drop()) setPageNav;

    @action 
    updownVote(type) {
        this.cueHelpfulModal = true;
        if(type==='up') {
            set(this, 'isHelpful', true);
        } else {
            set(this, 'isHelpful', false);
        }
    }

    @action
    cueHelpful() {     
        set(this, 'cueHelpfulModal', false);
        set(this, 'helpful',  this.isHelpful);
        const CUE_HELPFUL = `${CUE_TICKETS_TABLE_API}/${this.cue_id}/feedback`
        this.fetch.request(CUE_HELPFUL, {
            method: 'POST',
            body: {
                user_id: this.currentUser.userId,
                is_helpful: this.isHelpful,
                message: this.feedback
            }
        }).then(() => {
            this.flashMessages.success(this.intl.t("fs.solutions.insights.cues.cue_helpful.submit"))   
        }).catch(() => {
            set(this, 'helpful',  null);
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
        });
    }

    @action
    openAssignAgent(){
        this.modalProperties = {
            open: true,
            title: "fs.solutions.insights.cues.resolve_cue.assign_agent",
            subTitle: "fs.solutions.insights.cues.resolve_cue.assign_agent_desc",
            action: "assign_agent"
        }
    }

    @action
    openSolutionArticle() {
        this.modalProperties = {
            open: true,
            title: "fs.solutions.insights.cues.solution_article.title",
            subTitle: "fs.solutions.insights.cues.solution_article.sub_title",
            action: "solution_article"
        }
        run.later(() => document.getElementById('cue-solution-article').focus(),100);
    }
}
