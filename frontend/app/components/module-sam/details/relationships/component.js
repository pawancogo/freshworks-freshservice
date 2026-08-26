import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { RELATIONSHIP_MAP_DEFAULT_LEVEL } from 'freshservice/constants/sam/sam-constants';
import { ENTITY_TYPE } from 'freshservice/constants/relationship-map';


export default class Relationships extends Component {
    @service fetch;
    @service currentUser;
    @tracked currentSoftware;
    @tracked isListView = true;
    @tracked toggleModal = false;
    @tracked relationshipData;
    @tracked haveRelationshipData = false;
    @tracked showPageLoader = false;
    mapViewLevel = RELATIONSHIP_MAP_DEFAULT_LEVEL;

    get softwareName() {
        return this.args.model.sam.name;
    }

    get softwareID() {
        return this.args.model.sam.id
    }

    get workspaceId() {
        return this.args.model.sam.workspaceId;
    }

    get relationshipMapFullViewUrl() {
        return `/a/applications/${this.softwareID}/relationship-map`;
    }

    get relationshipMapUrl() {
        return `applications/${this.softwareID}/relationships?level=${this.mapViewLevel}`;
	}

    get addRelationshipPrivilige() {
        return this.currentUser.hasAbility('manage_ci', this.workspaceId);
    }

    constructor() {
        super(...arguments);
        this.currentSoftware = {
            id: this.softwareID,
            name: this.softwareName,
            type: ENTITY_TYPE.SOFTWARE
        };
        this.fetchRelationshipData.perform();
    }
    
    @(task(function*() {
        this.relationshipData = yield this.fetch.request(this.relationshipMapUrl).catch(() => {
            this.haveRelationshipData = false;
        });
        if ( this.relationshipData && this.relationshipData.meta ) {
            this.haveRelationshipData = this.relationshipData.meta.edge_count > 0; 
        } else {
            this.haveRelationshipData = false;
        }
    })) fetchRelationshipData;

    @action
    clearMap() {
        this.toggleModal = false;
    }

    @action
    reloadRelationshipData() {
        this.fetchRelationshipData.perform();
    }

    @action
    toggleProgressLoader(toggle) {
        this.showPageLoader = toggle;
    }
}