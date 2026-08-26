import Component from '@glimmer/component';

import { action } from '@ember/object';

export default class ModuleItilCommonProjectTemplateCardComponent extends Component {

    get templateDescription() {
        if (!this.args.template.description) {
            return false;
        } else {
            let eleNode = document.createElement('div');
            eleNode.innerHTML = this.args.template.description;
            return eleNode.textContent || false;
        }
    }

    @action
    useTemplate(template) {
        this.args.useTemplate(template, this.args.customTemplate);
    }

    @action
    previewTemplate(template) {
        this.args.previewTemplate(template);
    }
}
