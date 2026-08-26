import Component from '@glimmer/component';
import { IMPORT_BUTTONS_TO_RENDER } from 'freshservice/constants/clients/common';
import { inject as service } from '@ember/service';

export default class ImportButtonListComponent extends Component {
    @service('clients') clientsService;
    buttonsToRender = [];

    constructor() {
        super(...arguments);
        this.buttonsToRender = IMPORT_BUTTONS_TO_RENDER.filter((button) => {
            return this.clientsService[button.permission];
        });
    }
}