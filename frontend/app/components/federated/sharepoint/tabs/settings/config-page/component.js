import Component from '@glimmer/component';
import { action } from '@ember/object';
import { next } from '@ember/runloop';
import { LEARN_MORE_LINK, MAX_SITES_COUNT } from 'freshservice/constants/federated/sharepoint';
export default class FederatedSharepointTabsSettingsConfigPageComponent extends Component {
	inlineErrorElement = null;
	learnMoreLink = LEARN_MORE_LINK;
	maxSitesCount = MAX_SITES_COUNT;

	get model(){
		return this.args.model;
	}

	get accountUrl(){
		return `https://${this.model.domain}`;
	}

	@action
	onSave(){
		if(this.model.siteIds.length > this.maxSitesCount){
			next(()=>this.inlineErrorElement?.focus());
		}
		else{
			this.args.onSave();
		}
	}

	@action
	setInlineErrorElement(element){
		this.inlineErrorElement = element;
	}
}
