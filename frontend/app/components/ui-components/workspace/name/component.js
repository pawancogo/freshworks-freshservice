import Component from '@glimmer/component';

export default class WorkspaceNameComponent extends Component {
    get workspace() {
        return this.args.workspace;
    }

    get workspaceName() {
        return this.workspace?.name || '';
    }

    get workspaceState() {
        return this.workspace?.state || '';
    }
}