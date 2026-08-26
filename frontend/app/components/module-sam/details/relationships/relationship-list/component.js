import Component from '@glimmer/component';
import { tracked, cached } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action, computed, set } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { ENTITY_URL } from 'freshservice/constants/relationship-map';

export default class RelationshipList extends Component {
    @service intl;
    @service currentUser;
    @service fetch;
    @service flashMessages;
    @tracked curNode;
    @tracked deleteModalActive;

    get softwareID() {
        return this.args.softwareID;
    }

    get deleteRelationshipPrivilige() {
        return this.currentUser.hasAbility('manage_ci');
    }

    get detachUrl() {
        return `relationships/${this.curNode.edge.relationship_id}`;
    }

    /**
     * @returns Hashmap{} with keys<relationship_type> and values<entity_list>
     */
    @cached
    get relationshipData() {
        let resp = {};
        let relationshipList = this.args.relationshipData.relationships;
        if ( relationshipList ) {
            relationshipList.edges.forEach( (edge) => {
                if ( !resp[edge.relationship_name] ) {
                    resp[edge.relationship_name] = A();
                }
                const node = relationshipList.nodes.find( (node) =>
                    edge.stream == 'down' ? node.id === edge.target_id :
                    node.id === edge.source_id
                );
                node.edge = edge;
                set(node, 'link', this.getDetailLink(node));    
                resp[edge.relationship_name].push(node);
            });
        }
        return resp;
    }

    
    /**
     * @returns Detail link page based on node type  
     */
    getDetailLink(node) {
        return `${ENTITY_URL[node.type]}${node.id}`;
    }

    @computed
    get deleteModalConfirmationMsg() {
        return htmlSafe(`${this.intl.t("fs.applications.detail.relationship.delete_relationship_desc", {
            stream: this.curNode.edge.stream,
            relationship_name: this.curNode.edge.relationship_name,
            name: this.curNode.name,
            entity_type: this.curNode.asset_type_name || this.curNode.type  
        })}`);
    }

    @action
    onDeleteNode(node) {
        this.curNode = node;
        this.deleteModalActive = true;
    }

    @action
    deleteRelationship() {
        this.deleteModalActive = false;
        this.detachNode();
    }
    
    detachNode() {
        this.fetch.request(this.detachUrl, {method: 'DELETE'}).then( () => {
            this.args?.refreshRelationshipData?.perform();
            this.flashMessages.success(this.intl.t('fs.applications.detail.relationship.delete_relationship_success'));
        }).catch( () => {
            this.flashMessages.danger(this.intl.t('fs.applications.detail.relationship.delete_relationship_failed'));
        });
    }
    
}
