import Model, { attr, hasMany, belongsTo } from '@ember-data/model';
import { inject as service } from '@ember/service';
import { computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';

const Validations = buildValidations({
    name: {
        validators: [
            validator('presence', true),
            validator('length', {
                min: 1,
                max: 255
            })
        ]
    },
    workspaceId:validator('presence', true)
});

export default class Category extends Model.extend(Validations) {
    @service currentAccount;
    @service solutions;

    @attr('string') name;
    @attr('string') description;
    @attr('number') position;
    @attr('string') createdAt;
    @attr('string') updatedAt;
    @attr('boolean') defaultCategory;
    @hasMany('folder') folders;
    @attr() visibleInPortals;
    @attr('raw', {
        defaultValue() {
            return {}
        }
    }) translations;

    @attr('number') workspaceId;
    @belongsTo('workspace', { async: true }) workspace;

    get displayName() {
        if(!this.solutions.isDefaultLanguage) {
            return this.translations[this.solutions.currentLang]?.name || this.name;
        }

        return this.name;
    }

    get displayDesc() {
        if(!this.solutions.isDefaultLanguage) {
            return this.translations[this.solutions.currentLang]?.description || this.description;
        }

        return this.description;
    }
}
