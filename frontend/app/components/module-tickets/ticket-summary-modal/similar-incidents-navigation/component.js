import Component from '@glimmer/component';
import { action } from '@ember/object';
export default class ModuleTicketsTicketSummaryModalSimilarIncidentsNavigationComponent extends Component {

    get similarIncidentsList() {
        return this.args.similarIncidentsList;
    }

    get isFirst() {
        return (this.similarIncidentsList.firstObject.displayId === this.args.currentSiId)
    }
    
    get isLast() {
        return (this.similarIncidentsList.lastObject.displayId === this.args.currentSiId);
    }

    @action
    gotoPrevIncident() {
        this.args.gotoPrevIncident();
    }
    
    @action
    gotoNextIncident() {
        this.args.gotoNextIncident();
    }
}
