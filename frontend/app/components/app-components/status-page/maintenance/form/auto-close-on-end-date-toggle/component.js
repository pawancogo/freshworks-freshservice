import Component from '@glimmer/component';
import EmberObject, { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

/**
 * Component for managing the "Auto Close on End Date" setting
 * for status page maintenance.
 * Provides a toggle switch to enable or disable this feature.
 *
 * @class AutoCloseOnEndDateToggleComponent
 * @extends Component
 */
export default class AutoCloseOnEndDateToggleComponent extends Component {
  @service intl;
  @reads('args.model') statusMaintenance;
  @reads('args.fieldOptions.onToggle') onToggle;

  constructor() {
    super(...arguments);
    this.settings = EmberObject.create({
      isAutoEndEnabled: !this.statusMaintenance.skipAutoCloseOnEndDate
    });
  }

  /**
   * Schema for the "Auto Close on End Date" toggle switch.
   * Provides label text for the UI.
   *
   * @property autoCloseOnEndDateSchema
   * @type {Object}
   */
  get autoCloseOnEndDateSchema() {
    return {
      label: this.intl.t('fs.status_page.schedule_maintenance.form.auto_close_on_end_date_settings.label')
    };
  }

  /**
   * Handles the change event of the toggle switch.
   * Updates the model's `skipAutoCloseOnEndDate` property
   * based on the toggle value.
   *
   * @method handleToggleChange
   * @param {Object} _model - The settings model.
   * @param {String} _property - The name of the property being changed.
   * @param {Boolean} value - The new value of the toggle switch.
   */
  @action
  handleToggleChange(_model, _property, value) {
    if (this.onToggle) {
      this.onToggle(this.statusMaintenance, 'skipAutoCloseOnEndDate', !value);
    }
  }
}