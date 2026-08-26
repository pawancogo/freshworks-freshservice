import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { action, set } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { CUE_TICKETS_TABLE_API, CUE_TICKETS_LIMIT } from 'freshservice/constants/solutions/knowledge-cue';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { isBlank } from '@ember/utils';

export default class ModuleSolutionsInsightsKnowledgeCuesCueResolveCueComponent extends Component {
	@service fetch;
	@service agentsGroups;
	@service intl;
	@service fetch;
	@service router;
	@service flashMessages;
	@service router;
	@service currentAccount;
	@service currentUser;
	@service store;
	@service workspaces;

	@tracked selectedWorkspace;
	@tracked group;
	@tracked agent;
	@tracked assignObject = {
		"description_html": ""
	};
	@tracked noArticles = true;
	@tracked articles = [];
	@tracked article = {}
	@tracked showArticleKeywords = false;
	@tracked cueKeywords = A(this.args.cue.keywords);
	@tracked selectedChoice = A([]);
	@tracked showWarning = true;

	constructor() {
		super(...arguments);
		this.cueKeywords = A(this.cueKeywords.map((item) => {
			return {
				title: item,
				cue: true
			}
		}))
		this.agentsGroups.fetchAgentsGroupsTask.perform();
		this.assignAgentDefaultHTML();
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}
	
	get disableAgentGroups() {
		return this.isMultiWorkspaceMode ? isBlank(this.selectedWorkspace) : false;
	}

	get workspaceList() {
				return this.workspaces.allWorkspaces;
		}

	get groups() {
		// If a agent is selected before the group selection, then only groups of the agent should be listed
		if (!this.group && this.agent) {
			return this.agentsGroups.groups.filter(group => {
				let agentBelongsToGroup = this.agent.groupIds?.includes(+group.id);

				// In a multiworkspace mode we additionally check if the group belongs the selected workspace as well
				if (this.selectedWorkspace) {
					return (group.workspaceId === +this.selectedWorkspace.id) && agentBelongsToGroup;
				}
			});
		} else if (this.selectedWorkspace) {
			return this.agentsGroups.getGroupObjectsByWorkspace(+this.selectedWorkspace.id);
		} 
		return this.agentsGroups.groups;
	}

	get groupAgents() {
		let agents;
		if (this.selectedWorkspace && !this.group) {
			agents = this.agentsGroups.agents.filter(agent => {
				return agent.workspaceIds?.includes(+this.selectedWorkspace.id);
			})
		} else if(this.group){
			agents = this.agentsGroups.agents.filter((agent) => {
				return agent.groupIds.find(groupId => this.group.id == groupId);
			});
		} else{
			agents = this.agentsGroups.agents;
		}
		return agents;
	}
	
	get noteFieldOptions(){
		return {
			richText: true,
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			height: 380,
			renderInPlace: true
		}
	}

	assignAgentDefaultHTML(){
		let totalTicketsCount =  this.args.cue.tickets ? this.args.cue.tickets.details.length : 0;
		let ticketsCount = totalTicketsCount > CUE_TICKETS_LIMIT ? CUE_TICKETS_LIMIT : totalTicketsCount;
		let ticketsHtmlStr = "";
		for(let i=0; i<ticketsCount; i++){
			const { 
				"ticket_display_id": ticketDisplayId,
				"human_display_id": humanDisplayId
			} = this.args.cue.tickets.details[i];

			const url = this.router.urlFor('tickets.show.index', ticketDisplayId);
			ticketsHtmlStr += `<a href='${url}'>#${humanDisplayId}</a>, `;
		}
		ticketsHtmlStr = ticketsHtmlStr.substring(0, ticketsHtmlStr.length - 2);
		if(totalTicketsCount > 5){
			ticketsHtmlStr += this.intl.t("fs.solutions.insights.cues.resolve_cue.more_tickets", {count:(totalTicketsCount-5)});
		}
		let htmlString = `<div style='border: 1px solid #EBEFF3; border-radius:4px;'>
				<div style='background: #F5F7F9; padding: 12px; color: #12344D;'>
					${this.intl.t("fs.solutions.insights.cues.resolve_cue.description_question", {summary_text: this.args.cue.summary_text})}
					<div style='padding-top: 18px;'>
						<img src="/a/assets/inline-svg/app-colored-icons/freddy-new.svg" class="ember-svg size-16 m0" alt="Freddy Icon" />
						<span style='font-weight: 600; font-size: 14px; padding-left: 0px; color: #12344D;'>${this.intl.t("fs.knowledge_insights.topic_description")}</span>
					</div>
					<p style='padding-top: 12px; color: #12344D;'>${this.args.cue.summary}</p>
					<div style='padding-top: 12px; font-weight: 600; color: #12344D;' contenteditable='false' class='article-insight-btn'>
						<a class='btn create-article-btn' href='${window.location.protocol}//${window.location.host}/a/solutions/articles/new?cue=%{CUE_SNAPSHOT_ID}'>${this.intl.t("fs.solutions.insights.cues.resolve_cue.create_article")}</a>
						<a class='btn view-insight-btn' href='${window.location.protocol}//${window.location.host}/a/knowledge-insights?cueId=%{CUE_SNAPSHOT_ID}&showCueDetails=true'>${this.intl.t("fs.solutions.insights.cues.resolve_cue.view_cue_details")}</a>
					</div>
				</div>`;
		if(ticketsCount){
			htmlString += `<div style='background: #FFF; padding: 15px 17px; border-top: 1px solid #EBEFF3; color: #475867;'>
				<h4 style='font-weight: 600;font-size: 12px; line-height: 14px; padding-bottom: 6px;'>${this.intl.t("fs.solutions.insights.cues.tabs.tickets")}</h4>
				${ticketsHtmlStr}
			</div>`;
		}
		htmlString += "</div><p></p>";
		this.assignObject.description_html = htmlString;
		this.assignObject.summary_text = this.args.cue.summary_text;
	}
	
	@action
	onUpdateNote(fieldObject, fieldName, safeString) {
		set(this.assignObject,fieldName, safeString.toString());
	}

	@action
		onWorkspaceChange(workspace){
				this.selectedWorkspace = workspace;
				set(this.assignObject, 'workspace_id', workspace?.id);
				this.group = null;
				this.agent = null;
		}

	@action
	onGroupChange(group){
		set(this.assignObject,"group_id", group && group.id);
		this.group = group;
	}

	@action 
	onAgentChange(agent){
		set(this.assignObject,"responder_id", agent && agent.id);
		this.agent = agent;
	}

	@action
	assignCue(){
		let assignURL = `${CUE_TICKETS_TABLE_API}/${this.args.cue.id}/assign`
		this.fetch.request(assignURL, {
			method: 'POST',
			body: {
				"cue": this.assignObject
			}
		}).then(() => {
			set(this.args.modalOptions, "open", false);
			set(this.args.cueModel, "isAssigned", true);
			this.flashMessages.success(this.intl.t("fs.solutions.insights.cues.cue_assigned"));
			this.args.onAssignSuccessful?.();  
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}).finally(() => {
			if (!this.args.onAssignSuccessful) {
				this.router.transitionTo('solutions.index.insights');
			}
		});
	}
	@(task(function*(event) {
		if(!event.target.value) {
			set(this, 'noArticles', true)
			return '';
		}
		yield timeout(500);
		let fetch_article = `${CUE_TICKETS_TABLE_API}/search_articles?search_term=${event.target.value}`;
		yield this.fetch.request(fetch_article, {
			method: 'GET',
		}).then((res) => {
			set(this, 'noArticles', false)
			set(this, 'articles', res.search_results || [])
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

	}).restartable()) searchArticles;

	@action
	showArticleDetail(article) {
		set(this, 'showArticleKeywords', true);
		set(this, 'article', article)
		let keywords = article.keywords.map((item) => {
			return {
				title: item,
				cue: false
			}
		})
		set(this, 'selectedChoice', A([]));
		this.selectedChoice.pushObjects(A(keywords));
		this.selectedChoice.pushObjects(A(this.cueKeywords))
		
		run.later(() => {
			 //we can't able to style parent element based on child element, power select multiple doesn't provide class for selected choice
			document.querySelectorAll('.highlight-keyword').forEach(val => {        
				val.parentElement.classList.add('highlight-cue')
			})
		}, 0);
	}
	
	
	@action
	onChange(value) {
		set(this, 'selectedChoice', A(value))
	}

	@action
	onclose(value) {
		if(value.lastSearchedText) {
			this.selectedChoice.pushObject({ title: value.lastSearchedText, cue: false});
		}
	}

	@action
	cancelModal() {
		this.selectedWorkspace = null;
		this.group = null;
				this.agent = null;
		set(this, 'noArticles', true);
		set(this, 'showArticleKeywords', false)
	}

	@action
	submitModal() {
		const uniqueKeywords = [...new Set(this.selectedChoice.map(item => item.title))]
		this.fetch.request(`solutions/articles/${this.article.id}`,{
			method: 'PUT',
			body: {
				keywords: uniqueKeywords,
				knowledge_cue_id: this.args.cue.id
			}
		}).then(() => {
			this.router.transitionTo('solutions.index.insights')
			this.flashMessages.success(this.intl.t("fs.solutions.insights.cues.solution_article.success_msg"))   
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
		});
	}

	@action
	warningAlertClose() {
		set(this, "showWarning", false)
	}

}
