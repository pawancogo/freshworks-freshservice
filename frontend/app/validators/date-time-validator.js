import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

// ERROR: index.js:69 Uncaught (in promise) Error: You defined the class DateTimeValidator that extends from Ember.Object using native class syntax,
// but you didn't mark it with the @classic decorator. All user classes that extend from this class must be marked as @classic, since they use classic features.
// If you want to remove the @classic decorator, you must remove the base class. For components, you can do this by converting to Glimmer components.
// For plain classes that extend from EmberObject, you can convert them into plain native classes that do not extend from EmberObject.
@classic
export default class DateTimeValidator extends BaseValidator {
    @service intl;

    validate(value, options, model) {

        if(model.visibleTill) {
            return model.visibleTillDateTime ? true : this.intl.t('fs.dashboard.announcements.time_field_error');
        }

        return true;
    }
}
