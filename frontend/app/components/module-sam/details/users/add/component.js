import Component from '@ember/component';
import { get, computed, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default Component.extend({
  classNames: ['add-user', 'sam-detail-actions'],

  fetch: service(),
  store: service(),
  currentAccount: service(),

  createTrigger: false,

  // adding form scope as we are using ember-dynamic-form fields directly for user creation which expects formscope
  addUserFormScope: computed(function() {
    return { 'showErrorMessage': false };
  }),

  init() {
    set(this, 'hosturl', get(this, 'fetch').host);
    set(this, 'userModel', get(this, 'store').createRecord('application-user'));
    this._super(...arguments);
  },

  userNullify() {
    set(this.userModel, 'selectedLicense', null);
    set(this.userModel, 'userId', null);
  },

  saveAction: task(function* () {
    let model = get(this, 'userModel');
    let errorMsg = '';

    let payload = {
      'application_users': [{
        'user_id': get(model, 'userId'),
        'license_id': get(model, 'selectedLicense.id')
      }]
    };

    let options = {
      method: 'post',
      body: payload
    };

    let url = `applications/${this.get('model.sam').id}/users`;
    set(this.addUserFormScope, 'showErrorMessage', true);
    let { validations } = yield model.validate();

    if (validations.isValid) {
      get(this, 'fetch').request(url, options)
        .then(() => {

          this.setProperties({
            createTrigger     : false,
            addUserFormScope  : {
              showErrorMessage: false
            }
          });

          this.userNullify();
          get(this, 'flashMessages').success(this.get('intl').t('fs.applications.detail.user.add_success'));
          this.refreshUserTable();
        }).catch((error) => {
          error.application_users[0].errors.forEach((error) => {
            errorMsg = (error.code === 'application_user_present')
              ? get(this, 'intl').t('fs.applications.detail.user.user_exist')
              : (
                get(this, 'intl').t('fs.applications.detail.user.contract_exhausted_create')
              );
            get(this, 'flashMessages').danger(errorMsg);
          });
        });
    }
  }).drop(),

  actions: {
    // common license change handler for allocate and deallocate license
    onLicenseChange(selected) {
      set(this.userModel, 'selectedLicense', selected);
    },

    closeCallBack() {
      set(this.addUserFormScope, 'showErrorMessage', false);
      this.userNullify();
    }
  }
});
