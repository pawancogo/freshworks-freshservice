import Component from '@glimmer/component';

export default class MapSupportMessageComponent extends Component {

    model = null;

    constructor() {
        super(...arguments);
        this.model = this.args.model;
    }

    get iconClass() {
        return `ember-svg size-16 ${this.model.get('portal__warning')?.iconClass}`;
    }

    get isWarningPresent() {
        const warning = this.model.get('portal__warning');
        return warning != null && Array.isArray(warning.messages) && warning.messages.length > 0;
    }

    get warningMessages() {
        return this.model.get('portal__warning')?.messages;
    }

    get type() {
        return this.model.get('portal__warning')?.type;
    }
}