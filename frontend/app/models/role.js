import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import Copyable from 'ember-data-copyable';
import { ROLE_TYPE_ID_CLASS_MAP } from 'freshservice/constants/admin/roles/common';

const Validations = buildValidations({
    name: validator('presence', true)
});

export default class Role extends Model.extend(Copyable, Validations) {
    @attr('string') name;
    @attr('string') description;
    @attr('boolean') default;
    @attr('number') roleType;
    @attr('number') userCount;
    @attr() scopes;
    @attr() privileges;
    @attr() reportPrivileges;

    get class() {
        return ROLE_TYPE_ID_CLASS_MAP[this.roleType];
    }
}
