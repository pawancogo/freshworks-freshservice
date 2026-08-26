import EmberObject from '@ember/object';
import classic from 'ember-classic-decorator';
@classic
export default class ChildTicketsCustomModel extends EmberObject {
    id = "";
    displayId = "";
    humanDisplayId = "";
    subject = "";
    dueBy = "";
    requester = "";
    status = "";
    priority = "";
    state = "";
    createdAt = "";
    responderName = "";
    workspaceId = "";
    slaPaused = "";
	predecessorTicket = "";
}
