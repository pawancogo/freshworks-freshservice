import classic from "ember-classic-decorator";
import ValidatorsMessages from 'ember-intl-cp-validations/validators/messages';

@classic
export default class Messages extends ValidatorsMessages {
    prefix = 'fs';
}
